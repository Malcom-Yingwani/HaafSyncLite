import type { AssetChanges, NewAsset } from "./api";
import type { Asset, AssetEvent } from "./types";

/** Add or replace an asset, but only if it is newer than the one we have. */
export function upsertAsset(assets: Asset[], incoming: Asset): Asset[] {
  const existing = assets.find((asset) => asset.id === incoming.id);

  // We already have this version or a newer one: ignore it
  if (existing && incoming.version <= existing.version) {
    return assets;
  }

  // Otherwise drop the old copy (if any) and add the incoming one
  const others = assets.filter((asset) => asset.id !== incoming.id);
  return [...others, incoming].sort((a, b) => a.name.localeCompare(b.name));
}

/** Remove an asset by id. */
export function removeAsset(assets: Asset[], id: string): Asset[] {
  return assets.filter((asset) => asset.id !== id);
}

/** Apply one WebSocket event to the list. */
export function applyEvent(assets: Asset[], event: AssetEvent): Asset[] {
  if (event.type === "deleted") {
    return removeAsset(assets, event.asset.id);
  }
  return upsertAsset(assets, event.asset);
}

/**
 * The fields the user actually changed, compared with the snapshot the form
 * was opened with. Sending only these means a retry after a conflict never
 * overwrites someone else's change to a field the user did not touch.
 */
export function getChanges(original: NewAsset, values: NewAsset): AssetChanges {
  const changes: AssetChanges = {};
  if (values.name !== original.name) changes.name = values.name;
  if (values.location !== original.location) changes.location = values.location;
  if (values.status !== original.status) changes.status = values.status;
  if (values.note !== original.note) changes.note = values.note;
  return changes;
}
