import type { Asset } from "../types";

interface Props {
  assets: Asset[];
}

/** Renders the assets as a list, colour-coded by status. */
export function AssetList({ assets }: Props) {
  if (assets.length === 0) {
    return <p className="empty">No assets yet.</p>;
  }

  return (
    <ul className="asset-list">
      {assets.map((asset) => {
        const status = asset.status.toLowerCase();
        return (
          <li key={asset.id} className={`asset asset-${status}`}>
            <div className="asset-main">
              <strong className="asset-name">{asset.name}</strong>
              <span className="asset-location">{asset.location}</span>
              {asset.note && <span className="asset-note">{asset.note}</span>}
            </div>
            <div className="asset-meta">
              <span className={`badge badge-${status}`}>{asset.status}</span>
              <span className="asset-version">v{asset.version}</span>
            </div>
          </li>
        );
      })}
    </ul>
  );
}
