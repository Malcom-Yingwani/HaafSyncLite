import { useEffect, useState } from "react";
import type { AssetChanges, NewAsset } from "./api";
import { AssetForm } from "./components/AssetForm";
import { AssetList } from "./components/AssetList";
import { ConnectionBadge } from "./components/ConnectionBadge";
import { Modal } from "./components/Modal";
import { StatusCounter } from "./components/StatusCounter";
import { Toast } from "./components/Toast";
import type { Asset } from "./types";
import { ERROR_MS, useAssets } from "./useAssets";
import type { ActionResult } from "./useAssets";
import "./App.css";

interface Notice {
  kind: "conflict" | "error" | "info" | "success";
  text: string;
}

/** How long each kind of message stays on screen. */
const NOTICE_MS = { error: ERROR_MS, info: ERROR_MS, success: 4000, conflict: 8000 };

function App() {
  const { assets, connected, error, clearError, highlighted, addAsset, editAsset, removeAssetById } =
    useAssets();
  const [editingId, setEditingId] = useState<string | null>(null);
  const [notice, setNotice] = useState<Notice | null>(null);
  // Keeps the "latest on the server" box in the pop-up after a conflict,
  // even once the message itself has faded away
  const [showLatest, setShowLatest] = useState(false);
  // The version the pop-up was opened with. A save sends this one, so a change
  // made by someone else while the pop-up is open is caught as a conflict.
  // After a conflict it becomes null, meaning "use the latest version".
  const [baseVersion, setBaseVersion] = useState<number | null>(null);
  // Whether the "Add asset" form is expanded
  const [addOpen, setAddOpen] = useState(false);

  // Messages disappear by themselves. A new message restarts the timer.
  useEffect(() => {
    if (!notice) return;
    const timer = window.setTimeout(() => setNotice(null), NOTICE_MS[notice.kind]);
    return () => window.clearTimeout(timer);
  }, [notice]);

  // Always the latest version of the asset, so a retry uses the new version number
  const editingAsset = assets.find((asset) => asset.id === editingId);

  // We were editing something that has since been deleted by someone else:
  // close the pop-up and say so. (Updating state while rendering is allowed
  // when it is guarded like this and settles on the next render.)
  if (editingId !== null && editingAsset === undefined) {
    setEditingId(null);
    setShowLatest(false);
    setNotice({ kind: "info", text: "The asset you were editing was deleted by someone else." });
  }

  function showResult(result: ActionResult, successText?: string) {
    if (result === "ok") {
      setNotice(successText ? { kind: "success", text: successText } : null);
    } else if (result === "conflict") {
      setNotice({
        kind: "conflict",
        text: "Someone else changed this asset. The latest values are shown below. Review them and save again.",
      });
    } else if (result === "gone") {
      setNotice({ kind: "info", text: "That asset no longer exists. It was deleted by someone else." });
    } else {
      setNotice({ kind: "error", text: "Could not reach the server. Your change was not saved." });
    }
  }

  async function handleAdd(values: NewAsset): Promise<ActionResult> {
    const result = await addAsset(values);
    showResult(result, "Asset added.");
    if (result === "ok") setAddOpen(false); // tuck the form away again
    return result;
  }

  async function handleEdit(_values: NewAsset, changes: AssetChanges): Promise<ActionResult> {
    if (!editingAsset) return "gone";

    const nothingChanged = Object.keys(changes).length === 0;
    const result = nothingChanged
      ? "ok"
      : await editAsset(
          { ...editingAsset, version: baseVersion ?? editingAsset.version },
          changes,
        );

    showResult(result, nothingChanged ? undefined : "Changes saved.");
    setShowLatest(result === "conflict");
    // The next save, after the user has seen the latest values, uses the latest version
    if (result === "conflict") setBaseVersion(null);
    if (result === "ok" || result === "gone") setEditingId(null); // closes the pop-up
    return result;
  }

  async function handleDelete(asset: Asset) {
    if (!window.confirm(`Delete "${asset.name}"?`)) return;
    showResult(await removeAssetById(asset), "Asset deleted.");
    if (editingId === asset.id) setEditingId(null);
  }

  function startEditing(asset: Asset) {
    setNotice(null);
    setShowLatest(false);
    setBaseVersion(asset.version);
    setEditingId(asset.id);
  }

  function stopEditing() {
    setNotice(null);
    setShowLatest(false);
    setEditingId(null);
  }

  // Messages are pinned to the top of the screen so they cannot be missed.
  // While the pop-up is open they are drawn inside it, because the pop-up
  // covers everything else on the page.
  const toasts = (error || notice) && (
    <div className="toasts">
      {error && <Toast kind="error" text={error} onClose={clearError} />}
      {notice && <Toast kind={notice.kind} text={notice.text} onClose={() => setNotice(null)} />}
    </div>
  );

  return (
    <main className="app">
      <header className="app-header">
        <h1>HaafSync Lite</h1>
        <ConnectionBadge connected={connected} />
      </header>

      {!editingAsset && toasts}

      <StatusCounter assets={assets} />

      <section className="add-panel">
        <button
          type="button"
          className="add-toggle"
          aria-expanded={addOpen}
          onClick={() => setAddOpen(!addOpen)}
        >
          <span className="add-toggle-chevron" aria-hidden="true">
            ▸
          </span>
          Add asset
        </button>
        {addOpen && <AssetForm onSubmit={handleAdd} />}
      </section>

      <AssetList
        assets={assets}
        connected={connected}
        highlighted={highlighted}
        editingId={editingAsset?.id ?? null}
        onEdit={startEditing}
        onDelete={handleDelete}
      />

      {editingAsset && (
        <Modal onClose={stopEditing}>
          {toasts}

          {showLatest && (
            <div className="latest">
              <strong>Latest on the server (v{editingAsset.version})</strong>
              <span>
                {editingAsset.name} · {editingAsset.location} · {editingAsset.status}
                {editingAsset.note ? ` · ${editingAsset.note}` : ""}
              </span>
            </div>
          )}

          {/* key = asset id: a new asset gives a fresh form, but a conflict keeps the typed values */}
          <AssetForm
            key={editingAsset.id}
            asset={editingAsset}
            onSubmit={handleEdit}
            onCancel={stopEditing}
          />
        </Modal>
      )}
    </main>
  );
}

export default App;
