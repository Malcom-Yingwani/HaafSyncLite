import { useEffect, useRef } from "react";
import type { ReactNode } from "react";

interface Props {
  onClose: () => void;
  children: ReactNode;
}

/**
 * A pop-up dialog built on the browser's native <dialog> element.
 * The browser gives us the dimmed backdrop, focus handling and the Escape key.
 */
export function Modal({ onClose, children }: Props) {
  const dialogRef = useRef<HTMLDialogElement>(null);

  useEffect(() => {
    const dialog = dialogRef.current;
    dialog?.showModal();
    return () => dialog?.close();
  }, []);

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      // Escape key: close through our own state instead of the browser's default
      onCancel={(event) => {
        event.preventDefault();
        onClose();
      }}
      // A click on the dimmed backdrop lands on the <dialog> element itself
      onClick={(event) => {
        if (event.target === dialogRef.current) onClose();
      }}
    >
      <div className="modal-body">{children}</div>
    </dialog>
  );
}
