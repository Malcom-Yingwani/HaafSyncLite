interface Props {
  kind: "conflict" | "error" | "info";
  text: string;
  onClose: () => void;
}

/** A message pinned to the top of the screen, with a close button. */
export function Toast({ kind, text, onClose }: Props) {
  return (
    <div className={`toast toast-${kind}`} role={kind === "info" ? "status" : "alert"}>
      <span>{text}</span>
      <button type="button" className="toast-close" aria-label="Dismiss message" onClick={onClose}>
        ×
      </button>
    </div>
  );
}
