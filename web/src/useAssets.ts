import { useEffect, useState } from "react";
import { listAssets, WS_URL } from "./api";
import { applyEvent } from "./assetStore";
import type { Asset, AssetEvent } from "./types";

/**
 * Owns the asset list and keeps it live.
 *
 * Connects to the WebSocket, loads the full list once connected, applies
 * every event with the version rule, and reconnects if the connection drops.
 */
export function useAssets() {
  const [assets, setAssets] = useState<Asset[]>([]);
  const [connected, setConnected] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    let socket: WebSocket | null = null;
    let retryTimer: number | undefined;
    let closedByUs = false;

    function connect() {
      const ws = new WebSocket(WS_URL);
      socket = ws; // kept in the outer variable so the cleanup can close it

      ws.onopen = () => {
        setConnected(true);
        setError(null);

        // Connect first, then fetch: nothing can be missed in between.
        // This also runs after every reconnect, to recover missed events.
        listAssets()
          .then(setAssets)
          .catch(() => setError("Could not load assets."));
      };

      ws.onmessage = (message) => {
        const event = JSON.parse(message.data) as AssetEvent;
        setAssets((previous) => applyEvent(previous, event));
      };

      ws.onclose = () => {
        setConnected(false);
        if (!closedByUs) {
          retryTimer = window.setTimeout(connect, 2000);
        }
      };
    }

    connect();

    // Cleanup: runs when the component goes away
    return () => {
      closedByUs = true;
      window.clearTimeout(retryTimer);
      socket?.close();
    };
  }, []);

  return { assets, connected, error };
}
