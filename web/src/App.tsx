import { AssetList } from "./components/AssetList";
import { ConnectionBadge } from "./components/ConnectionBadge";
import { useAssets } from "./useAssets";
import "./App.css";

function App() {
  const { assets, connected, error } = useAssets();

  return (
    <main className="app">
      <header className="app-header">
        <h1>HaafSync Lite</h1>
        <ConnectionBadge connected={connected} />
      </header>
      {error && <p className="error">{error}</p>}
      <AssetList assets={assets} />
    </main>
  );
}

export default App;
