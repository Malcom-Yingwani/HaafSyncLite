import { Wifi, WifiOff } from "lucide-react";

interface Props {
  connected: boolean;
}

/** Shows whether the live connection to the server is up. */
export function ConnectionBadge({ connected }: Props) {
  return (
    <span
      className={`connection ${connected ? "connection-online" : "connection-offline"}`}
      role="status"
    >
      <span className="connection-dot" />
      {connected ? "Live" : "Offline, reconnecting…"}
    </span>
  );
}
