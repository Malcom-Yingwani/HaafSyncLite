import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api.dart';
import 'asset_store.dart';
import 'messages.dart';
import 'models/asset.dart';
import 'offline_queue.dart';

/// What happened when the user tried an action, so the screen can show the
/// right message.
/// [queued] means the server could not be reached, so the change was saved
/// in the offline queue and will be sent later.
enum ActionResult { ok, conflict, gone, error, queued }

/// How long the "could not load" message stays on screen.
const _errorDuration = Duration(seconds: 5);

/// Reconnecting: wait this long after a drop before trying again, and give up
/// on an attempt that takes longer than the timeout. Together they keep the
/// time to come back after the server returns at about 2 seconds at most.
const _retryDelay = Duration(milliseconds: 500);
const _connectTimeout = Duration(milliseconds: 1500);

/// Holds the asset list and keeps it live over the WebSocket.
/// This is the Flutter version of useAssets.ts: screens listen to it and
/// rebuild whenever notifyListeners() is called.
class AssetService extends ChangeNotifier {
  /// The list to show, sorted by name: the server's list with any offline
  /// changes laid on top. Rebuilt in _notify().
  List<Asset> assets = [];

  /// The server's list, exactly as we last heard it. The truth.
  List<Asset> _server = [];

  /// Changes made while offline, waiting to be sent.
  List<PendingAction> _queue = [];
  int _localCount = 0;
  bool _flushing = false;

  /// A message about the last sync of the queue, and whether it is a problem
  /// (some changes were dropped). Clears itself after a few seconds.
  String? notice;
  bool noticeIsProblem = false;
  Timer? _noticeTimer;

  /// How many changes are waiting to be sent.
  int get pendingCount => _queue.length;

  /// True if this asset has a change waiting to be sent.
  bool isPending(String id) => _queue.any((a) => a.assetId == id);

  /// True while the WebSocket is open.
  bool connected = false;

  /// Set when loading the list fails. Clears itself after a few seconds.
  String? error;

  /// Identifies this app instance to the backend. New on every app start.
  final String clientId = 'mobile-${DateTime.now().microsecondsSinceEpoch}';

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retryTimer;
  Timer? _errorTimer;

  /// True while one connection attempt is running, so two never overlap.
  bool _connecting = false;

  /// True while the list is being reloaded from the server. Events that arrive
  /// in that window are remembered, so the reload cannot undo them.
  bool _loading = false;
  final Set<String> _changedDuringLoad = {};
  final Set<String> _deletedDuringLoad = {};

  /// Set when we close the connection on purpose, so we do not reconnect.
  bool _closedByUs = false;

  /// Call once when the app starts.
  void start() {
    _closedByUs = false;
    _connect();
  }

  /// Tell the screens something changed, unless we are shutting down.
  void _notify() {
    if (_closedByUs) return;
    assets = applyQueue(_server, _queue);
    notifyListeners();
  }

  /// Open the WebSocket, then load the list.
  Future<void> _connect() async {
    if (_connecting || _closedByUs) return;
    _connecting = true;

    try {
      // pingInterval: the app pings the server every 5 seconds. If the server
      // stops answering (it crashed, or the network dropped silently), the
      // socket is closed and we notice we are offline.
      final channel = IOWebSocketChannel.connect(
        Uri.parse(wsUrl),
        pingInterval: const Duration(seconds: 5),
      );
      _channel = channel;

      // Throws if the server cannot be reached. The timeout stops a half-open
      // connection from hanging here forever, which would end the retries.
      await channel.ready.timeout(_connectTimeout);
      _connecting = false;

      if (_closedByUs) {
        channel.sink.close().ignore();
        return;
      }

      // Open: we are live
      connected = true;
      error = null;
      _notify();

      // Listen first, then fetch, so nothing that happens during the fetch
      // is missed
      _subscription = channel.stream.listen(
        _handleMessage,
        onDone: () => _handleClosed(channel),
        onError: (_) => _handleClosed(channel),
      );

      // Send what was changed offline first, then load the server's list
      await _flushQueue();
      await _loadAssets();
    } catch (_) {
      _connecting = false;
      _handleClosed();
    }
  }

  /// Reload the full list from the server and make it the new list. Assets
  /// the server no longer has (deleted, or the database was reset while we
  /// were offline) disappear, so rows never pile up after a reconnect.
  Future<void> _loadAssets() async {
    if (_loading) return;
    _loading = true;
    _changedDuringLoad.clear();
    _deletedDuringLoad.clear();

    try {
      final fetched = await listAssets();
      _server = replaceWithFetched(
        _server,
        fetched,
        changedDuringLoad: _changedDuringLoad,
        deletedDuringLoad: _deletedDuringLoad,
      );
      error = null;
    } catch (_) {
      // The message fades by itself
      error = loadFailedMessage;
      _errorTimer?.cancel();
      _errorTimer = Timer(_errorDuration, clearError);
    } finally {
      _loading = false;
    }
    _notify();
  }

  /// Reload the list from the server (used by pull to refresh).
  Future<void> refresh() => _loadAssets();

  /// Hide the error message.
  void clearError() {
    _errorTimer?.cancel();
    if (error != null) {
      error = null;
      _notify();
    }
  }

  /// One message from the server.
  void _handleMessage(dynamic message) {
    final json = jsonDecode(message as String) as Map<String, dynamic>;
    final event = AssetEvent.fromJson(json);

    // While the list is reloading, remember what changed so the reload cannot
    // bring back a deleted asset or undo a newer version
    if (_loading) {
      final id = event.asset.id;
      if (event.type == 'deleted') {
        _deletedDuringLoad.add(id);
        _changedDuringLoad.remove(id);
      } else {
        _changedDuringLoad.add(id);
        _deletedDuringLoad.remove(id);
      }
    }

    // Our own echo needs no special code: the version rule ignores it
    _server = applyEvent(_server, event);
    _notify();
  }

  /// The socket closed, errored or never opened. [from] is the socket that
  /// reported it: a report from an old socket is ignored, so a late message
  /// from a dead connection cannot disturb a newer one.
  void _handleClosed([WebSocketChannel? from]) {
    if (from != null && !identical(from, _channel)) return;

    if (connected) {
      connected = false;
      _notify();
    }
    _scheduleReconnect();
  }

  /// Try again shortly, unless we closed on purpose.
  void _scheduleReconnect() {
    if (_closedByUs) return;

    // Drop the old socket so dead ones do not pile up
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close().ignore();
    _channel = null;

    _retryTimer?.cancel();
    _retryTimer = Timer(_retryDelay, _connect);
  }

  /// Called by Flutter when the service is thrown away.
  @override
  void dispose() {
    _closedByUs = true;
    _retryTimer?.cancel();
    _errorTimer?.cancel();
    _noticeTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close().ignore();
    super.dispose();
  }

  /// True for failures that mean "the server could not be reached", as
  /// opposed to the server answering with an error.
  bool _isNetworkError(Object e) =>
      e is TimeoutException || e is SocketException || e is ClientException;

  /// Run an action and turn the possible failures into an [ActionResult].
  /// [asset] is the asset being changed, or null when adding. [enqueue] saves
  /// the change in the offline queue; it runs when we are offline, when the
  /// request cannot reach the server, or when the asset only exists locally.
  Future<ActionResult> _perform(
    Asset? asset,
    Future<void> Function() action,
    void Function() enqueue,
  ) async {
    final localOnly = asset != null && isLocalId(asset.id);
    if (!connected || localOnly) {
      enqueue();
      _notify();
      return ActionResult.queued;
    }

    try {
      await action();
      _notify();
      return ActionResult.ok;
    } on ConflictException catch (conflict) {
      // Someone else got there first: show their version instead
      _server = upsertAsset(_server, conflict.current);
      _notify();
      return ActionResult.conflict;
    } on NotFoundException {
      // The asset was deleted by someone else
      if (asset != null) _server = removeAsset(_server, asset.id);
      _notify();
      return ActionResult.gone;
    } catch (e) {
      if (_isNetworkError(e)) {
        enqueue();
        _notify();
        return ActionResult.queued;
      }
      return ActionResult.error;
    }
  }

  Future<ActionResult> addAsset({
    required String name,
    required String location,
    required Status status,
    String? note,
  }) =>
      _perform(
        null,
        () async {
          final saved = await createAsset(
            name: name,
            location: location,
            status: status,
            note: note,
            clientId: clientId,
          );
          _server = upsertAsset(_server, saved);
        },
        () {
          _localCount++;
          _queue = queueAdd(_queue, '$localIdPrefix$_localCount', {
            'name': name,
            'location': location,
            'status': status.apiValue,
            'note': note,
          });
        },
      );

  /// [changes] comes from getChanges(). [version] is the version the user
  /// last saw. It defaults to the version of [asset] in the list.
  Future<ActionResult> editAsset(
    Asset asset,
    Map<String, dynamic> changes, {
    int? version,
  }) {
    final seen = version ?? asset.version;
    return _perform(
      asset,
      () async {
        final saved = await updateAsset(asset.id, changes, seen, clientId);
        _server = upsertAsset(_server, saved);
      },
      () => _queue = queueEdit(_queue, asset, changes, seen),
    );
  }

  Future<ActionResult> removeAssetById(Asset asset, {int? version}) {
    final seen = version ?? asset.version;
    return _perform(
      asset,
      () async {
        await deleteAsset(asset.id, seen);
        _server = removeAsset(_server, asset.id);
      },
      () => _queue = queueDelete(_queue, asset, seen),
    );
  }

  /// Send the queued changes to the server, oldest first. Called each time
  /// the connection comes back. If the server cannot be reached part-way, the
  /// rest stay queued for the next time.
  Future<void> _flushQueue() async {
    if (_flushing || _queue.isEmpty) return;
    _flushing = true;

    var synced = 0;
    var dropped = 0;

    try {
      for (final action in List.of(_queue)) {
        try {
          await _send(action);
          synced++;
        } on ConflictException catch (conflict) {
          // Someone changed it while we were offline: their version wins
          _server = upsertAsset(_server, conflict.current);
          dropped++;
        } on NotFoundException {
          dropped++;
        } catch (e) {
          if (_isNetworkError(e)) break; // try the rest next time
          dropped++;
        }
        // Sent, or refused for good: either way it leaves the queue
        _queue = _queue.where((a) => !identical(a, action)).toList();
      }
    } finally {
      _flushing = false;
    }

    _notify();
    if (dropped > 0 && synced > 0) {
      _showNotice(syncedAndDroppedMessage(synced, dropped), problem: true);
    } else if (dropped > 0) {
      _showNotice(droppedMessage(dropped), problem: true);
    } else if (synced > 0) {
      _showNotice(syncedMessage(synced), problem: false);
    }
  }

  /// Send one queued action.
  Future<void> _send(PendingAction action) async {
    final f = action.fields;
    switch (action.type) {
      case PendingType.add:
        final saved = await createAsset(
          name: f['name'] as String,
          location: f['location'] as String,
          status: Status.fromApi(f['status'] as String),
          note: f['note'] as String?,
          clientId: clientId,
        );
        _server = upsertAsset(_server, saved);
      case PendingType.edit:
        final saved = await updateAsset(
          action.assetId,
          f,
          action.baseVersion,
          clientId,
        );
        _server = upsertAsset(_server, saved);
      case PendingType.delete:
        await deleteAsset(action.assetId, action.baseVersion);
        _server = removeAsset(_server, action.assetId);
    }
  }

  void _showNotice(String text, {required bool problem}) {
    notice = text;
    noticeIsProblem = problem;
    _noticeTimer?.cancel();
    _noticeTimer = Timer(const Duration(seconds: 5), clearNotice);
    _notify();
  }

  /// Hide the sync message.
  void clearNotice() {
    _noticeTimer?.cancel();
    if (notice != null) {
      notice = null;
      _notify();
    }
  }
}
