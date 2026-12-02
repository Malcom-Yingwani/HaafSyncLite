// The offline queue: changes made while the server cannot be reached.
//
// Each change is kept as a PendingAction. The list the user sees is the
// server's list with the pending changes laid on top (applyQueue), so an
// offline edit shows up at once. When the connection returns, the service
// sends the actions to the server one by one.
//
// Everything here is plain functions on lists, with no network and no
// Flutter, so it is easy to read and to test.

import 'asset_store.dart';
import 'models/asset.dart';

/// Ids of assets created offline start with this. The server has not seen
/// them yet; it gives them a real id when the add is sent.
const localIdPrefix = 'local-';

bool isLocalId(String id) => id.startsWith(localIdPrefix);

enum PendingType { add, edit, delete }

/// One change waiting to be sent.
class PendingAction {
  PendingAction({
    required this.type,
    required this.assetId,
    required this.baseVersion,
    Map<String, dynamic>? fields,
  }) : fields = fields ?? {};

  final PendingType type;

  /// The asset this change is about (a local id for an add).
  final String assetId;

  /// The version the user last saw. Sent with an edit or delete, so a change
  /// made by someone else in the meantime is caught as a conflict (409).
  final int baseVersion;

  /// For an add: name, location, status, note. For an edit: only the changed
  /// fields. Unused for a delete.
  final Map<String, dynamic> fields;
}

PendingAction? _find(List<PendingAction> queue, String assetId) =>
    queue.where((a) => a.assetId == assetId).firstOrNull;

/// Queue a new asset.
List<PendingAction> queueAdd(
  List<PendingAction> queue,
  String localId,
  Map<String, dynamic> fields,
) =>
    [
      ...queue,
      PendingAction(
        type: PendingType.add,
        assetId: localId,
        baseVersion: 0,
        fields: fields,
      ),
    ];

/// Queue an edit. There is at most one pending action per asset: a second
/// edit is merged into the first (the later value wins), and an edit of an
/// asset that is still waiting to be added just changes the add. This also
/// keeps the first action's version, so we never conflict with ourselves.
List<PendingAction> queueEdit(
  List<PendingAction> queue,
  Asset asset,
  Map<String, dynamic> changes,
  int version,
) {
  final existing = _find(queue, asset.id);

  if (existing == null) {
    return [
      ...queue,
      PendingAction(
        type: PendingType.edit,
        assetId: asset.id,
        baseVersion: version,
        fields: changes,
      ),
    ];
  }

  // Nothing to merge into a delete (a deleted asset cannot be edited)
  if (existing.type == PendingType.delete) return queue;

  return queue.map((a) {
    if (!identical(a, existing)) return a;
    return PendingAction(
      type: a.type,
      assetId: a.assetId,
      baseVersion: a.baseVersion,
      fields: {...a.fields, ...changes},
    );
  }).toList();
}

/// Queue a delete. Deleting something that was never added just cancels the
/// add. Otherwise the delete replaces any pending edit.
List<PendingAction> queueDelete(
  List<PendingAction> queue,
  Asset asset,
  int version,
) {
  final existing = _find(queue, asset.id);
  final others = queue.where((a) => a.assetId != asset.id).toList();

  if (isLocalId(asset.id)) return others;

  return [
    ...others,
    PendingAction(
      type: PendingType.delete,
      assetId: asset.id,
      baseVersion: existing?.baseVersion ?? version,
    ),
  ];
}

/// The list to show: the server's list with every pending change applied.
List<Asset> applyQueue(List<Asset> server, List<PendingAction> queue) {
  var result = [...server];

  for (final action in queue) {
    switch (action.type) {
      case PendingType.add:
        result = [...result, _assetFromFields(action)];
      case PendingType.edit:
        result = result
            .map((a) => a.id == action.assetId
                ? _withChanges(a, action.fields)
                : a)
            .toList();
      case PendingType.delete:
        result = removeAsset(result, action.assetId);
    }
  }

  result.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return result;
}

/// A stand-in for an asset the server has not created yet.
Asset _assetFromFields(PendingAction action) {
  final f = action.fields;
  return Asset(
    id: action.assetId,
    name: f['name'] as String,
    location: f['location'] as String,
    status: Status.fromApi(f['status'] as String),
    note: f['note'] as String?,
    version: 0,
    updatedAt: DateTime.now(),
    updatedBy: 'pending',
  );
}

/// [asset] with the changed fields replaced.
Asset _withChanges(Asset asset, Map<String, dynamic> changes) => Asset(
      id: asset.id,
      name: (changes['name'] as String?) ?? asset.name,
      location: (changes['location'] as String?) ?? asset.location,
      status: changes.containsKey('status')
          ? Status.fromApi(changes['status'] as String)
          : asset.status,
      // A note can be changed to null, so check the key, not the value
      note: changes.containsKey('note')
          ? changes['note'] as String?
          : asset.note,
      version: asset.version,
      updatedAt: asset.updatedAt,
      updatedBy: asset.updatedBy,
    );
