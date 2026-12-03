# HaafSync Lite

A small asset-status app that stays in sync across three technologies. A technician changes a machine's status on the **Flutter mobile app** and it appears on the **Vite + React web dashboard** within about 2 seconds, with no refresh. The same works the other way round. A **FastAPI + SQLite backend** is the single source of truth.

Built for the Handhaaf technical code challenge.

| Part    | Stack                                                       | Folder                |
| ------- | ----------------------------------------------------------- | --------------------- |
| Backend | Python 3.12, FastAPI, SQLite (`sqlite3`), WebSocket, pytest | [`backend/`](backend) |
| Web     | Vite, React, TypeScript                                     | [`web/`](web)         |
| Mobile  | Flutter (Dart), Android emulator or device                  | [`mobile/`](mobile)   |

## Features

- Asset list with colour-coded status (OK green, WARNING amber, FAULT red) on web and mobile
- Add, edit (status, note, name, location) and delete assets
- Live updates over a WebSocket, no refresh
- OK / WARNING / FAULT counter on both clients
- Clear Live / Offline indicator on both clients; automatic reconnect in about 2 seconds
- Conflict handling: a stale write is refused with `409`, the latest record is shown and the user can retry
- Success, error and conflict messages with the same wording on both clients
- Web: row highlight when an asset changes, collapsible add form
- **Bonus (mobile): offline queue.** Changes made offline are kept, shown as "Queued", and sent when the connection returns

## Quick start

This takes about 30 minutes the first time, mostly downloads. The steps use Windows PowerShell; on macOS or Linux the commands are the same.

### Step 0: Install the tools (once)

| Tool | What it is for | Where to get it |
| --- | --- | --- |
| Git | Downloads the project | https://git-scm.com/downloads |
| Docker Desktop | Runs the backend and the website | https://www.docker.com/products/docker-desktop |
| Flutter | Builds the mobile app | https://docs.flutter.dev/get-started/install |
| Android Studio | Provides the Android phone emulator | https://developer.android.com/studio |

After installing, **open Docker Desktop and wait until it says it is running.** Then open PowerShell and check everything is installed. Each command should print a version number, not an error:

```powershell
git --version
docker --version
flutter --version
```

Run `flutter doctor` and follow any red items it reports for Android (it tells you what to install). The Visual Studio warning can be ignored.

### Step 1: Get the project

```powershell
git clone https://github.com/Malcom-Yingwani/HaafSyncLite.git
cd HaafSyncLite
```

### Step 2: Start the backend and the website

In the `HaafSyncLite` folder:

```powershell
docker compose up --build
```

The first run downloads a lot and can take several minutes. It is ready when the log stops scrolling and you can open these in a browser:

| What | Address |
| --- | --- |
| Web dashboard | http://localhost:8080 |
| Backend API (should show a list of 5 assets) | http://localhost:8000/assets |
| API documentation | http://localhost:8000/docs |

Leave this window open; closing it stops the app. Open a **new** PowerShell window for the next steps.

To stop everything, press `Ctrl+C` in that window. To start again from the five sample assets, run `docker compose down -v` first.

### Step 3: Create and start the phone emulator (once)

The mobile app runs on a virtual Android phone on your computer.

1. Open **Android Studio**. On the welcome screen choose **More Actions** then **Virtual Device Manager** (inside a project: **Tools** then **Device Manager**).
2. Click **Create Device**, pick a phone such as **Pixel 8**, click **Next**.
3. Pick a recent **system image** (for example the newest "API" version), click **Download** if it asks, then **Next** and **Finish**.
4. Click the **play button** next to your new device. A phone window opens. **Wait until you see the phone's home screen** (a minute or two the first time).

Or from PowerShell:

```powershell
flutter emulators                        # lists emulators and their ids
flutter emulators --launch <id>          # starts one
```

Check the emulator is ready:

```powershell
flutter devices
```

You should see a line containing `emulator-5554` (the number may differ). If you only see Windows, Chrome or Edge, the emulator is not running yet. Do not choose those; the app is built for Android.

### Step 4: Run the mobile app

```powershell
cd mobile
flutter pub get
flutter run -d emulator-5554
```

Use the exact emulator name from `flutter devices`. The first build takes a few minutes. When it finishes, the app opens on the emulator and shows five assets and a green **Live** badge.

While `flutter run` is active, press `r` for a quick reload, or `q` to quit.

### Step 5: Try it

1. Open http://localhost:8080 in your browser and look at the emulator side by side.
2. On the phone, tap an asset, change its status and tap **Save changes**. The website updates within about 2 seconds.
3. On the website, click **Edit** on an asset and change it. The phone updates.

More things to try are in [Manual test scenarios](#manual-test-scenarios).

### Using a real phone instead of the emulator

1. On the phone, turn on **Developer options** and **USB debugging**, then connect it with a USB cable and accept the prompt on the phone.
2. Connect the phone and the computer to the **same Wi-Fi network**.
3. Find the computer's address: run `ipconfig` and note the **IPv4 Address** (for example `192.168.1.50`).
4. Run:
   ```powershell
   cd mobile
   flutter run --dart-define=API_URL=http://192.168.1.50:8000
   ```
   (use your own address). If it cannot connect, allow Docker through the Windows firewall for private networks.

Tested on the Android emulator. iOS was not tried.

### If something goes wrong

| What you see | What to do |
| --- | --- |
| `docker: command not found`, or "cannot connect to the Docker daemon" | Open Docker Desktop and wait until it is running, then try again |
| `docker compose up` fails with "no such host" or a pull error | A network or DNS problem. Try another network, turn off any VPN, then retry |
| Port 8000 or 8080 "already in use" | Another program is using it. Close it, or run `docker compose down` and retry |
| `flutter devices` shows no emulator | Start the emulator (Step 3) and wait for the home screen |
| The emulator closes by itself or is very slow | Close it, restart it from Device Manager with **Cold Boot Now**, and close other heavy programs |
| App shows **Offline** or "Can't reach the server" | Check that Step 2 is still running and http://localhost:8000/assets works in your browser |
| Build fails with Android SDK or licence errors | Run `flutter doctor --android-licenses` and accept everything, then `flutter doctor` |
| Website is empty after reloading while the backend is stopped | Expected: it loads assets once it can connect. Start the backend and it fills in |

## Running without Docker

**Backend**

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate            # Windows PowerShell; on macOS/Linux: source .venv/bin/activate
pip install -r requirements-dev.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

`--host 0.0.0.0` is needed so the emulator or a phone can reach the server. The database file is `haafsync.db` in the current folder; change it with the `DATABASE_PATH` environment variable.

**Web**

```bash
cd web
npm install
npm run dev
```

The API address comes from `VITE_API_URL` (default `http://localhost:8000`). In Docker it is set at build time, because Vite writes it into the bundle.

## Tests

```bash
cd backend
pytest
```

Each test uses its own temporary database. They cover:

- creating an asset (sets version 1, validates input)
- updating an asset (version goes up by one)
- stale update returns `409` with the current record
- delete, stale delete (`409`) and delete of a missing asset (`404`)

The clients are checked by hand. See [Manual test scenarios](#manual-test-scenarios).

## API

| Method   | Path                     | Purpose                              | Success | Errors              |
| -------- | ------------------------ | ------------------------------------ | ------- | ------------------- |
| `GET`    | `/assets`                | List all assets                      | `200`   |                     |
| `GET`    | `/assets/{id}`           | One asset                            | `200`   | `404`               |
| `POST`   | `/assets`                | Create                               | `201`   | `422`               |
| `PATCH`  | `/assets/{id}`           | Partial update, guarded by `version` | `200`   | `404`, `409`, `422` |
| `DELETE` | `/assets/{id}?version=N` | Delete, guarded by `version`         | `200`   | `404`, `409`        |
| `WS`     | `/ws`                    | Server pushes events                 |         |                     |

**Asset**

```json
{
  "id": "6f1c0b1e-...-uuid",
  "name": "CNC Lathe 4",
  "location": "Workshop B",
  "status": "FAULT",
  "note": "Spindle motor tripped",
  "version": 3,
  "updated_at": "2026-12-02T14:05:11.482913Z",
  "updated_by": "web-1a2b3c"
}
```

**Update request.** Send only the fields that changed, plus the version you last saw:

```json
{ "status": "OK", "version": 3, "client_id": "web-1a2b3c" }
```

**Conflict response (`409`).** The body is the current record, so the client can show it and let the user retry:

```json
{
  "id": "...",
  "name": "CNC Lathe 4",
  "status": "WARNING",
  "version": 4,
  "updated_by": "mobile-8842"
}
```

**WebSocket events.** After every successful write the server sends this to all connected clients:

```json
{ "type": "updated", "asset": { "...full asset..." } }
```

`type` is `created`, `updated` or `deleted`. Clients only listen; all writes go through REST.

## How sync works

**The big picture.** Clients write through REST. The backend checks the version, saves, and pushes the result to every client over a WebSocket.

```mermaid
flowchart LR
    Web["Web client<br/>React"]
    Mobile["Mobile app<br/>Flutter"]
    API["Backend<br/>FastAPI"]
    DB[("SQLite<br/>source of truth")]

    Web -- "REST: add, edit, delete" --> API
    Mobile -- "REST: add, edit, delete" --> API
    API -- "read and write,<br/>version check" --> DB
    API -. "WebSocket push<br/>after every change" .-> Web
    API -. "WebSocket push<br/>after every change" .-> Mobile
```

Solid arrows are requests from a client. Dotted arrows are pushes from the server.

**One edit, then a conflict.** Both clients start with asset X at version 3. The mobile app saves first, so the web client's later save is stale.

```mermaid
sequenceDiagram
    participant M as Mobile
    participant S as Backend
    participant W as Web

    Note over M,W: Both show asset X at version 3

    M->>S: PATCH X (status OK, version 3)
    Note over S: Version 3 matches. Save. Version becomes 4
    S-->>M: 200, X at version 4
    S-->>M: push, X at version 4 (ignored, already held)
    S-->>W: push, X at version 4 (applied, row highlights)

    Note over W: Web form was opened at version 3
    W->>S: PATCH X (note changed, version 3)
    Note over S: Version 3 is stale
    S-->>W: 409, current record X at version 4
    Note over W: Shows the latest values and a message
    W->>S: PATCH X (note changed, version 4)
    S-->>W: 200, X at version 5
```

The rules behind this are explained step by step below.

1. **Version numbers.** Every asset has a `version` that the server raises by one on each write.
2. **Clients send the version they last saw.** A form remembers the version it was _opened_ with and sends that on save.
3. **Stale writes are refused.** The server runs one atomic statement, `UPDATE ... WHERE id = ? AND version = ?`. If no row changed, it checks whether the asset exists: missing means `404`, present means `409` with the current record.
4. **After a `409`** the client shows the latest values and a message. The next save uses the latest version, so the user decides.
5. **Push.** After each write the server broadcasts the full updated asset to every WebSocket client.
6. **No duplicates or flicker from your own echo.** The server also sends the change back to the client that made it. A client applies an incoming asset only if its version is newer than the one it already holds, so its own echo changes nothing. Updates only ever move forward, so late or repeated events cannot roll an asset back.
7. **No gap at startup.** A client opens the WebSocket first, then loads the list, so a change made during the load arrives as an event instead of being lost.
8. **Reconnect.** After any reconnect the client reloads the whole list. On mobile the server's list replaces the local one, keeping only newer events that arrived during the load and honouring deletions seen during it, so rows never pile up after an outage or a database reset.
9. **Fast offline detection.** A 1.5 s connect timeout, a 500 ms retry delay and (on mobile) a ping every 5 s mean a returning server is noticed in about 2 seconds.

### Mobile offline queue

When the server cannot be reached, add, edit and delete are saved in a queue on the phone and shown straight away, marked "Queued". When the connection returns they are sent oldest first, then the list reloads.

- There is at most one queued change per asset. A second edit merges into the first, and deleting something that was never sent cancels its add. The first change's version is kept, so a queued edit never conflicts with the user's own earlier edit.
- If someone else changed or deleted the asset meanwhile, the server answers `409` or `404`. Their version wins, the queued change is dropped and the user is told.
- If the connection drops part-way, the remaining changes stay queued.

## Design choices

**Version numbers instead of timestamps.** Phones, browsers and servers have clocks that disagree, and two writes can land in the same millisecond. A counter that only the server increments gives a strict order with nothing to compare across machines. It also makes the conflict check a single cheap SQL condition.

**Reject, don't merge.** A stale write is refused and the user chooses what to do. Nothing is silently overwritten. Merging automatically would need rules for every field, which is a lot for a small app. Edits send only the changed fields, so a retry never overwrites a field the user did not touch.

**The server is the source of truth.** Clients never invent data. They apply what the server confirms (except queued offline changes, which are shown as pending until sent).

**WebSocket for push, REST for writes.** Writes get normal status codes and validation. The socket only carries events, which keeps it simple.

**`sqlite3` directly, no ORM.** The data model is one table and every query is short and visible. It keeps the sync rule (`WHERE version = ?`) easy to read.

**One responsibility per file.** On the backend, `routes.py` handles HTTP and status codes, `crud.py` holds the sync rules, `realtime.py` holds the connection manager. On mobile, the model, API client, pure list logic, service (state and sockets) and widgets are separate, so the logic can be read without the UI.

**Plain tools on the clients.** The web uses React hooks and native `<dialog>`. The mobile uses `ChangeNotifier` and `ListenableBuilder`, with no state-management package.

## Limitations

- **Single server process.** The list of WebSocket connections is in memory, so the backend must run one worker. Several workers or servers would need a shared message bus such as Redis pub/sub.
- **No authentication.** Not required by the brief. CORS allows any origin and `updated_by` is a random client id, not a user.
- **Events are not replayed.** A client that was offline misses events and repairs itself by reloading the whole list on reconnect. That is fine for a few assets but would not scale to thousands.
- **Broadcast is not part of the database transaction.** If the server stops right after saving but before broadcasting, clients learn about the change at their next reload or reconnect.
- **Offline queue lives in memory.** Closing the app while offline loses queued changes. Saving them to disk (for example with `shared_preferences`) is the next step. Conflicting queued changes are dropped, not merged.
- **A queued add edited while it is syncing** may close the edit sheet with a "deleted" message, because the temporary local id is replaced by the server's id.
- **Last write wins per field after a conflict.** After a `409` the user retries with the latest version, so whoever saves last wins for the fields they changed.
- **No automated client tests.** The backend has pytest tests; the web and mobile clients are checked by the manual scenarios below.
- **Not production hardened.** No rate limiting, pagination, migrations or HTTPS. The mobile app allows plain HTTP for local development.
- **Tested on Android only** (emulator).

## Manual test scenarios

Start the backend and web with Docker, and the mobile app on an emulator.

1. **Mobile to web.** Change a status on mobile. The web list, counter and row highlight update within about 2 seconds.
2. **Web to mobile.** Edit an asset on web. The mobile list and counter update.
3. **Add and delete.** Add on one client, see it on the other. Delete it, see it disappear.
4. **No duplicate on echo.** Add an asset on mobile. It appears once on both clients.
5. **Conflict.** Open the same asset on both clients. Save on web, then save on mobile. Mobile shows the conflict message and the latest values; saving again works.
6. **Deleted while editing.** Open an asset on mobile, delete it on web. Mobile closes the sheet and says it was deleted.
7. **Backend down.** Stop the backend (`docker compose stop backend`). Both clients show Offline and keep the assets they already loaded. Start it again (`docker compose start backend`). Both return to Live in about 2 seconds.
8. **Database reset while offline.** Stop the backend, run `docker compose down -v`, start it again. No duplicate or old rows remain on either client.
9. **Offline queue.** With the backend stopped, edit, add and delete on mobile. Rows show "Queued". Start the backend. The changes sync and a green message appears; web shows them.
10. **Offline conflict.** Edit an asset on mobile while offline, change the same asset on web, then reconnect. Mobile shows an amber message and keeps the web value.

## Repository layout

```
HaafSyncLite/
├── backend/            FastAPI app
│   ├── app/            routes.py, crud.py, models.py, realtime.py, database.py, seed.py, main.py
│   ├── tests/          pytest tests
│   └── Dockerfile
├── web/                Vite + React + TypeScript
│   ├── src/            App.tsx, useAssets.ts, api.ts, assetStore.ts, components/
│   └── Dockerfile      builds with Node, serves with nginx
├── mobile/             Flutter app
│   └── lib/            main.dart, api.dart, asset_service.dart, asset_store.dart,
│                       offline_queue.dart, messages.dart, models/, screens/, widgets/
├── docker-compose.yml  backend (8000) + web (8080)
└── README.md
```
