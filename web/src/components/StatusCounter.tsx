import type { Asset, Status } from "../types";

interface Props {
  assets: Asset[];
}

const STATUSES: Status[] = ["OK", "WARNING", "FAULT"];

/** Shows how many assets are in each status. Updates live with the list. */
export function StatusCounter({ assets }: Props) {
  const counts = assets.reduce<Record<Status, number>>(
    (totals, asset) => {
      totals[asset.status] += 1;
      return totals;
    },
    { OK: 0, WARNING: 0, FAULT: 0 },
  );

  return (
    <div className="status-counter">
      {STATUSES.map((status) => (
        <span key={status} className={`badge badge-${status.toLowerCase()}`}>
          {status} {counts[status]}
        </span>
      ))}
    </div>
  );
}
