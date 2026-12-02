import { useEffect, useState } from "react";
import {
  ConflictError,
  NotFoundError,
  createAsset,
  deleteAsset,
  listAssets,
  updateAsset,
  WS_URL,
} from "./api";
import type { AssetChanges, NewAsset } from "./api";
import { applyEvent, removeAsset, upsertAsset } from "./assetStore";
import { getClientId } from "./clientId";
import type { Asset, AssetEvent } from "./types";

/** How long the "could not load" message stays on screen. */
export const ERROR_MS = 5000;

/**
 * Reconnecting: wait this long after a drop before trying again, and give up
 * on an attempt that takes longer than the timeout. Together they keep the
 * time to come back after the server returns at about 2 seconds at most.
 */
const RETRY_MS = 500;
const CONNECT_TIMEOUT_MS = 1500;

/** What happened when we tried to save a change. */
export type ActionResult = "ok" | "conflict" | "gone" | "error";

/**
 * Remembers, per asset id, the newest version that should be highlighted.
 * It only ever moves forward, so an echo or a late, older event never
 * triggers a second highlight.
 */
type Highlights = Record<string, number>;

function raise(previous: Highlights, asset: Asset): Highlights {
  if ((previous[asset.id] ?? 0) >= asset.version) return previous;
  return { ...previous, [asset.id]: asset.version };
}

/**
 * Owns the asset list and keeps it live.
 *
 * Connects to the WebSocket, loads the full list once connected, applies
 * every event with the version rule, and reconnects if the connection drops.
 * Also provides the actions (add, edit, remove) that write to the server.
 */
export function useAssets() {
  const [assets, setAssets] = useState<Asset[]>([]);
  const [connected, setConnected] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [highlighted, setHighlighted] = useState<Highlights>({});

  useEffect(() => {
    let socket: WebSocket | null = null;
    let retryTimer: number | undefined;
    let connectTimer: number | undefined;
    let errorTimer: number | undefined;
    let closedByUs = false;

    function connect() {
      const ws = new WebSocket(WS_URL);
      socket = ws; // kept in the outer variable so the cleanup can close it

      // An attempt that hangs is cancelled, so the next one starts quickly
      window.clearTimeout(connectTimer);
      connectTimer = window.setTimeout(() => {
        if (ws.readyState === WebSocket.CONNECTING) ws.close();
      }, CONNECT_TIMEOUT_MS);

      ws.onopen = () => {
        window.clearTimeout(connectTimer);
        setConnected(true);
        setError(null);

        // Connect first, then fetch: nothing can be missed in between.
        // This also runs after every reconnect, to recover missed events.
        listAssets()
          .then(setAssets)
          .catch(() => {
            setError("Could not load assets.");
            // The message fades by itself
            window.clearTimeout(errorTimer);
            errorTimer = window.setTimeout(() => setError(null), ERROR_MS);
          });
      };

      ws.onmessage = (message) => {
        const event = JSON.parse(message.data) as AssetEvent;
        setAssets((previous) => applyEvent(previous, event));
        if (event.type !== "deleted") {
          setHighlighted((previous) => raise(previous, event.asset));
        }
      };

      ws.onclose = () => {
        window.clearTimeout(connectTimer);
        setConnected(false);
        if (!closedByUs) {
          retryTimer = window.setTimeout(connect, RETRY_MS);
        }
      };
    }

    connect();

    // Cleanup: runs when the component goes away
    return () => {
      closedByUs = true;
      window.clearTimeout(retryTimer);
      window.clearTimeout(connectTimer);
      window.clearTimeout(errorTimer);
      socket?.close();
    };
  }, []);

  /**
   * Runs a write request and turns every outcome into an ActionResult.
   * On a conflict, the server's current record replaces ours in the list.
   */
  async function perform(
    assetId: string,
    request: () => Promise<Asset>,
    onSuccess: (asset: Asset) => void,
  ): Promise<ActionResult> {
    try {
      onSuccess(await request());
      return "ok";
    } catch (caught) {
      if (caught instanceof ConflictError) {
        setAssets((previous) => upsertAsset(previous, caught.current));
        setHighlighted((previous) => raise(previous, caught.current));
        return "conflict";
      }
      if (caught instanceof NotFoundError) {
        setAssets((previous) => removeAsset(previous, assetId));
        return "gone";
      }
      return "error";
    }
  }

  async function addAsset(data: NewAsset): Promise<ActionResult> {
    try {
      const created = await createAsset(data, getClientId());
      setAssets((previous) => upsertAsset(previous, created));
      setHighlighted((previous) => raise(previous, created));
      return "ok";
    } catch {
      return "error";
    }
  }

  function editAsset(
    asset: Asset,
    changes: AssetChanges,
  ): Promise<ActionResult> {
    return perform(
      asset.id,
      () => updateAsset(asset.id, changes, asset.version, getClientId()),
      (updated) => {
        setAssets((previous) => upsertAsset(previous, updated));
        setHighlighted((previous) => raise(previous, updated));
      },
    );
  }

  function removeAssetById(asset: Asset): Promise<ActionResult> {
    return perform(
      asset.id,
      () => deleteAsset(asset.id, asset.version),
      (deleted) => setAssets((previous) => removeAsset(previous, deleted.id)),
    );
  }

  function clearError() {
    setError(null);
  }

  return {
    assets,
    connected,
    error,
    clearError,
    highlighted,
    addAsset,
    editAsset,
    removeAssetById,
  };
}
