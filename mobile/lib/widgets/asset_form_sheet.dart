import 'dart:async';

import 'package:flutter/material.dart';

import '../asset_service.dart';
import '../asset_store.dart';
import '../messages.dart';
import '../models/asset.dart';
import 'notice_box.dart';

/// Open the add/edit form as a bottom sheet. Pass [asset] to edit it, or
/// leave it out to add a new one.
Future<void> showAssetSheet(
  BuildContext context,
  AssetService service, {
  Asset? asset,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AssetFormSheet(service: service, asset: asset),
  );
}

/// The form for adding or editing an asset.
class AssetFormSheet extends StatefulWidget {
  const AssetFormSheet({super.key, required this.service, this.asset});

  final AssetService service;

  /// The asset being edited, or null when adding.
  final Asset? asset;

  @override
  State<AssetFormSheet> createState() => _AssetFormSheetState();
}

class _AssetFormSheetState extends State<AssetFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _location;
  late final TextEditingController _note;
  late Status _status;

  /// The asset as it was when the form opened. getChanges() compares against
  /// this so we only send the fields the user touched.
  late final Asset? _original;

  /// The version we send with a save or delete. It starts as the version the
  /// form opened with, so a change made by someone else while the form is
  /// open is caught as a conflict. After a conflict it becomes null, which
  /// means "use the latest version", so the retry goes through.
  int? _baseVersion;

  bool _saving = false;

  /// True once the sheet is closing, so we never close it twice.
  bool _closing = false;

  /// Set after a 409: the latest version from the server.
  Asset? _latest;

  /// The message at the top of the sheet. It fades after a few seconds.
  NoticeKind? _noticeKind;
  String _noticeText = '';
  Timer? _noticeTimer;

  @override
  void initState() {
    super.initState();
    _original = widget.asset;
    _baseVersion = _original?.version;
    _name = TextEditingController(text: _original?.name ?? '');
    _location = TextEditingController(text: _original?.location ?? '');
    _note = TextEditingController(text: _original?.note ?? '');
    _status = _original?.status ?? Status.ok;

    // Watch for the asset being deleted by someone else while we edit it
    widget.service.addListener(_onServiceChanged);
  }

  @override
  void dispose() {
    widget.service.removeListener(_onServiceChanged);
    _noticeTimer?.cancel();
    _name.dispose();
    _location.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Close the sheet if the asset we are editing was deleted by someone else.
  void _onServiceChanged() {
    final original = _original;
    // While we save or delete ourselves, the result handling does the work
    if (original == null || _saving || _closing || !mounted) return;

    final stillThere = widget.service.assets.any((a) => a.id == original.id);
    if (stillThere) return;

    _closing = true;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    showNoticeSnackBar(messenger, NoticeKind.info, editingDeletedMessage);
  }

  void _showNotice(NoticeKind kind, String text) {
    _noticeTimer?.cancel();
    setState(() {
      _noticeKind = kind;
      _noticeText = text;
    });
    _noticeTimer = Timer(noticeDurations[kind]!, () {
      if (mounted) setState(() => _noticeKind = null);
    });
  }

  void _clearNotice() {
    _noticeTimer?.cancel();
    setState(() => _noticeKind = null);
  }

  /// The latest copy of the asset being edited, or null if it is gone.
  Asset? _live() {
    final original = _original;
    if (original == null) return null;
    return widget.service.assets.where((a) => a.id == original.id).firstOrNull;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    // Grab these now: after an await the context may no longer be valid
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final service = widget.service;
    final original = _original;

    _noticeTimer?.cancel();
    setState(() {
      _saving = true;
      _noticeKind = null;
    });

    final name = _name.text.trim();
    final location = _location.text.trim();

    final ActionResult result;
    if (original == null) {
      result = await service.addAsset(
        name: name,
        location: location,
        status: _status,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      );
    } else {
      final live = _live();

      if (live == null) {
        result = ActionResult.gone;
      } else {
        final changes = getChanges(
          original,
          name: name,
          location: location,
          status: _status,
          note: _note.text,
        );
        if (changes.isEmpty) {
          _closing = true;
          navigator.pop();
          return;
        }
        result = await service.editAsset(
          live,
          changes,
          version: _baseVersion ?? live.version,
        );
      }
    }

    if (!mounted) return;

    switch (result) {
      case ActionResult.queued:
        _closing = true;
        navigator.pop();
        showNoticeSnackBar(messenger, NoticeKind.info, queuedMessage);
      case ActionResult.ok:
        _closing = true;
        navigator.pop();
        showNoticeSnackBar(
          messenger,
          NoticeKind.success,
          original == null ? addedMessage : savedMessage,
        );
      case ActionResult.conflict:
        // The list already holds the server's version. Keep the sheet open so
        // the user can review it and save again with the latest version.
        _baseVersion = null;
        setState(() {
          _saving = false;
          _latest = _live();
        });
        _showNotice(NoticeKind.conflict, conflictMessage);
      case ActionResult.gone:
        _closing = true;
        navigator.pop();
        showNoticeSnackBar(messenger, NoticeKind.info, goneMessage);
      case ActionResult.error:
        setState(() => _saving = false);
        _showNotice(NoticeKind.error, saveFailedMessage);
    }
  }

  Future<void> _delete() async {
    final original = _original;
    if (original == null) return;

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final service = widget.service;

    // Ask first: a delete cannot be undone
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete "${original.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final live = _live();
    if (live == null) {
      _closing = true;
      navigator.pop();
      showNoticeSnackBar(messenger, NoticeKind.info, goneMessage);
      return;
    }

    _noticeTimer?.cancel();
    setState(() {
      _saving = true;
      _noticeKind = null;
    });

    // Same rule as saving: a stale delete is refused with a 409
    final result = await service.removeAssetById(
      live,
      version: _baseVersion ?? live.version,
    );
    if (!mounted) return;

    switch (result) {
      case ActionResult.queued:
        _closing = true;
        navigator.pop();
        showNoticeSnackBar(messenger, NoticeKind.info, queuedMessage);
      case ActionResult.ok:
        _closing = true;
        navigator.pop();
        showNoticeSnackBar(messenger, NoticeKind.success, deletedMessage);
      case ActionResult.conflict:
        // Someone changed it first, so nothing was deleted
        _baseVersion = null;
        setState(() {
          _saving = false;
          _latest = _live();
        });
        _showNotice(NoticeKind.conflict, conflictMessage);
      case ActionResult.gone:
        _closing = true;
        navigator.pop();
        showNoticeSnackBar(messenger, NoticeKind.info, goneMessage);
      case ActionResult.error:
        setState(() => _saving = false);
        _showNotice(NoticeKind.error, saveFailedMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final latest = _latest;
    final original = _original;
    final noticeKind = _noticeKind;

    return Padding(
      // Lift the form above the keyboard
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                original == null ? 'Add asset' : 'Edit ${original.name}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (noticeKind != null) ...[
                NoticeBox(
                  kind: noticeKind,
                  text: _noticeText,
                  onClose: _clearNotice,
                ),
                const SizedBox(height: 12),
              ],
              if (latest != null) ...[
                LatestBox(latest: latest),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Name'),
                validator: (value) =>
                    (value == null || value.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _location,
                decoration: const InputDecoration(labelText: 'Location'),
                validator: (value) =>
                    (value == null || value.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              SegmentedButton<Status>(
                segments: [
                  for (final status in Status.values)
                    ButtonSegment(value: status, label: Text(status.apiValue)),
                ],
                selected: {_status},
                onSelectionChanged: (selection) =>
                    setState(() => _status = selection.first),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _note,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
                minLines: 1,
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(
                  _saving
                      ? 'Saving…'
                      : original == null
                          ? 'Add asset'
                          : 'Save changes',
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  if (original != null)
                    TextButton(
                      onPressed: _saving ? null : _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      child: const Text('Delete asset'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
