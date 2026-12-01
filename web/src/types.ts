export type Status = "OK" | "WARNING" | "FAULT";

export interface Asset {
  id: string;
  name: string;
  location: string;
  status: Status;
  note: string | null;
  version: number;
  updated_at: string;
  updated_by: string;
}

export interface AssetEvent {
  type: "created" | "updated" | "deleted";
  asset: Asset;
}
