import { useEffect, useRef } from "react";
import type { Asset } from "../types";

const FLASH_MS = 1800;

interface RowProps {
  asset: Asset;
  /** The version to highlight. Changes each time a newer version arrives. */
  highlight: number | undefined;
  editing: boolean;
  onEdit: (asset: Asset) => void;
  onDelete: (asset: Asset) => void;
}

function AssetRow({ asset, highlight, editing, onEdit, onDelete }: RowProps) {
  const rowRef = useRef<HTMLLIElement>(null);

  // Flash the row whenever a newer version of this asset arrives
  useEffect(() => {
    if (highlight === undefined) return;
    if (window.matchMedia?.("(prefers-reduced-motion: reduce)").matches) return;
    rowRef.current?.animate(
      [{ backgroundColor: "#fef08a" }, { backgroundColor: "#ffffff" }],
      { duration: FLASH_MS, easing: "ease-out" },
    );
  }, [highlight]);

  const status = asset.status.toLowerCase();

  return (
    <li ref={rowRef} className={`asset asset-${status}${editing ? " asset-editing" : ""}`}>
      <div className="asset-main">
        <strong className="asset-name">{asset.name}</strong>
        <span className="asset-location">{asset.location}</span>
        {asset.note && <span className="asset-note">{asset.note}</span>}
      </div>
      <div className="asset-meta">
        <span className={`badge badge-${status}`}>{asset.status}</span>
        <span className="asset-version">v{asset.version}</span>
        <button type="button" className="button" onClick={() => onEdit(asset)}>
          Edit
        </button>
        <button type="button" className="button button-danger" onClick={() => onDelete(asset)}>
          Delete
        </button>
      </div>
    </li>
  );
}

interface Props {
  assets: Asset[];
  /** False while the connection to the server is down. */
  connected: boolean;
  /** Asset id -> version to highlight (see useAssets). */
  highlighted: Record<string, number>;
  /** The id of the asset currently being edited, if any. */
  editingId: string | null;
  onEdit: (asset: Asset) => void;
  onDelete: (asset: Asset) => void;
}

/** Renders the assets as a list, colour-coded by status. */
export function AssetList({
  assets,
  connected,
  highlighted,
  editingId,
  onEdit,
  onDelete,
}: Props) {
  if (assets.length === 0) {
    // An empty list while offline means "not loaded", not "no assets"
    return (
      <p className="empty">
        {connected
          ? "No assets yet."
          : "Can't reach the server. Assets will appear when the connection returns."}
      </p>
    );
  }

  return (
    <ul className="asset-list">
      {assets.map((asset) => (
        <AssetRow
          key={asset.id}
          asset={asset}
          highlight={highlighted[asset.id]}
          editing={asset.id === editingId}
          onEdit={onEdit}
          onDelete={onDelete}
        />
      ))}
    </ul>
  );
}
