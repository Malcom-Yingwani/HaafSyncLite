import { useEffect, useState } from "react";
import { listAssets } from "./api";
import { AssetList } from "./components/AssetList";
import type { Asset } from "./types";
import "./App.css";

function App() {
  const [assets, setAssets] = useState<Asset[]>([]);
  const [error, setError] = useState<string | null>(null);

  // Runs once when the page loads: fetch the current list from the backend
  useEffect(() => {
    listAssets()
      .then(setAssets)
      .catch(() => setError("Could not load assets. Is the backend running?"));
  }, []);

  return (
    <main className="app">
      <h1>HaafSync Lite</h1>
      {error && <p className="error">{error}</p>}
      <AssetList assets={assets} />
    </main>
  );
}

export default App;
