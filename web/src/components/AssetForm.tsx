import { useState } from "react";
import type { FormEvent } from "react";
import type { AssetChanges, NewAsset } from "../api";
import { getChanges } from "../assetStore";
import type { Asset, Status } from "../types";
import type { ActionResult } from "../useAssets";

const STATUSES: Status[] = ["OK", "WARNING", "FAULT"];

interface Props {
  /** The asset being edited. Leave out to add a new one. */
  asset?: Asset;
  /** `values` is the whole form; `changes` is only what differs from the original. */
  onSubmit: (values: NewAsset, changes: AssetChanges) => Promise<ActionResult>;
  onCancel?: () => void;
}

/** One form for both adding and editing an asset. */
export function AssetForm({ asset, onSubmit, onCancel }: Props) {
  // Snapshot of the asset when the form opened. It deliberately does not
  // follow later updates, so we can tell which fields the user changed.
  const [original] = useState(asset);

  const [name, setName] = useState(asset?.name ?? "");
  const [location, setLocation] = useState(asset?.location ?? "");
  const [status, setStatus] = useState<Status>(asset?.status ?? "OK");
  const [note, setNote] = useState(asset?.note ?? "");
  const [submitting, setSubmitting] = useState(false);

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();

    const values: NewAsset = {
      name: name.trim(),
      location: location.trim(),
      status,
      note: note.trim() === "" ? null : note.trim(),
    };
    if (values.name === "" || values.location === "") return;

    setSubmitting(true);
    const changes = original ? getChanges(original, values) : values;
    const result = await onSubmit(values, changes);
    setSubmitting(false);

    // After a successful add, empty the form for the next one
    if (result === "ok" && !asset) {
      setName("");
      setLocation("");
      setStatus("OK");
      setNote("");
    }
  }

  return (
    <form className="asset-form" onSubmit={handleSubmit}>
      <h2>{asset ? `Edit ${asset.name}` : "Add asset"}</h2>

      <label>
        Name
        <input
          value={name}
          onChange={(e) => setName(e.target.value)}
          required
        />
      </label>

      <label>
        Location
        <input
          value={location}
          onChange={(e) => setLocation(e.target.value)}
          required
        />
      </label>

      <label>
        Status
        <select
          value={status}
          onChange={(e) => setStatus(e.target.value as Status)}
        >
          {STATUSES.map((option) => (
            <option key={option} value={option}>
              {option}
            </option>
          ))}
        </select>
      </label>

      <label>
        Note (optional)
        <input value={note} onChange={(e) => setNote(e.target.value)} />
      </label>

      <div className="form-actions">
        <button
          type="submit"
          className="button button-primary"
          disabled={submitting}
        >
          {submitting ? "Saving…" : asset ? "Save changes" : "Add asset"}
        </button>
        {onCancel && (
          <button type="button" className="button" onClick={onCancel}>
            Cancel
          </button>
        )}
      </div>
    </form>
  );
}
