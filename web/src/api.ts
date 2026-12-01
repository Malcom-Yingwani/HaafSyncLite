import type { Asset, Status } from "./types";

const API_URL = import.meta.env.VITE_API_URL ?? "http://localhost:8000";

/** Thrown on HTTP 409 */
export class ConflictError extends Error {
  current: Asset;

  constructor(current: Asset) {
    super("Version conflict");
    this.name = "ConflictError";
    this.current = current;
  }
}

/** Thrown on HTTP 404: the asset no longer exists. */
export class NotFoundError extends Error {
  constructor() {
    super("Asset not found");
    this.name = "NotFoundError";
  }
}

/** Fields entered when creating an asset. */
export interface NewAsset {
  name: string;
  location: string;
  status: Status;
  note: string | null;
}

/** Fields that can change in an update. Send only what changed. */
export type AssetChanges = Partial<NewAsset>;

/** Turns a response into data, or into the right typed error. */
async function parseResponse<T>(response: Response): Promise<T> {
  if (response.status === 409) {
    throw new ConflictError((await response.json()) as Asset);
  }
  if (response.status === 404) {
    throw new NotFoundError();
  }
  if (!response.ok) {
    throw new Error(`Request failed (${response.status})`);
  }
  return (await response.json()) as T;
}

export async function listAssets(): Promise<Asset[]> {
  const response = await fetch(`${API_URL}/assets`);
  return parseResponse<Asset[]>(response);
}

export async function createAsset(
  data: NewAsset,
  clientId: string,
): Promise<Asset> {
  const response = await fetch(`${API_URL}/assets`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ ...data, client_id: clientId }),
  });
  return parseResponse<Asset>(response);
}

export async function updateAsset(
  id: string,
  changes: AssetChanges,
  version: number,
  clientId: string,
): Promise<Asset> {
  const response = await fetch(`${API_URL}/assets/${id}`, {
    method: "PATCH",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ ...changes, version, client_id: clientId }),
  });
  return parseResponse<Asset>(response);
}

export async function deleteAsset(id: string, version: number): Promise<Asset> {
  const response = await fetch(`${API_URL}/assets/${id}?version=${version}`, {
    method: "DELETE",
  });
  return parseResponse<Asset>(response);
}

export const WS_URL = API_URL.replace(/^http/, "ws") + "/ws";
