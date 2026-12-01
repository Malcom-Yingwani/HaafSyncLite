const KEY = "haafsync-client-id";

/** A random id for this browser tab, kept for the life of the tab. */
export function getClientId(): string {
  let id = sessionStorage.getItem(KEY);
  if (!id) {
    id = crypto.randomUUID();
    sessionStorage.setItem(KEY, id);
  }
  return id;
}
