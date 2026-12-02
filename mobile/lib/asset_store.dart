import 'models/asset.dart';

/// Add or replace an asset, but only if it is newer than the one we have.
List<Asset> upsertAsset(List<Asset> assets, Asset incoming) {
  final existing = assets.where((a) => a.id == incoming.id).firstOrNull;

  // We already have this version or a newer one: ignore it
  if (existing != null && incoming.version <= existing.version) {
    return assets;
  }

  // Otherwise drop the old copy (if any) and add the incoming one
  final others = assets.where((a) => a.id != incoming.id);
  final next = [...others, incoming];
  next.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return next;
}

/// Remove an asset by id.
List<Asset> removeAsset(List<Asset> assets, String id) =>
    assets.where((a) => a.id != id).toList();

/// Apply one WebSocket event to the list.
List<Asset> applyEvent(List<Asset> assets, AssetEvent event) {
  if (event.type == 'deleted') {
    return removeAsset(assets, event.asset.id);
  }
  return upsertAsset(assets, event.asset);
}

/// The fields the user actually changed, compared with the snapshot the form
/// was opened with. Sending only these means a retry after a conflict never
/// overwrites someone else's change to a field the user did not touch.
Map<String, dynamic> getChanges(
  Asset original, {
  required String name,
  required String location,
  required Status status,
  String? note,
}) {
  // A blank note means "no note", which the backend stores as null
  final cleanNote = (note == null || note.trim().isEmpty) ? null : note.trim();

  final changes = <String, dynamic>{};
  if (name != original.name) changes['name'] = name;
  if (location != original.location) changes['location'] = location;
  if (status != original.status) changes['status'] = status.apiValue;
  if (cleanNote != original.note) changes['note'] = cleanNote;
  return changes;
}
