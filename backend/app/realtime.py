"""Real-time push to connected clients over WebSocket.

Clients (mobile and web) open a WebSocket to /ws and just listen. After every
successful write, routes.py asks the manager to broadcast an AssetEvent to all
of them. Clients never send data over the socket: writes go through REST.

Limit: the list of connections lives in memory, so this only works with a
single server process (see the single uvicorn worker in the Dockerfile).
"""

from fastapi import APIRouter, WebSocket, WebSocketDisconnect

from .models import AssetEvent


class ConnectionManager:
    """Keeps track of connected WebSocket clients and sends events to them."""

    def __init__(self):
        self.active_connections = []  # all connected WebSockets

    async def connect(self, websocket):
        """Accept a new client and add it to the list."""
        await websocket.accept()
        self.active_connections.append(websocket)

    def disconnect(self, websocket):
        """Remove a client. Safe to call even if it was already removed."""
        if websocket in self.active_connections:
            self.active_connections.remove(websocket)

    async def broadcast(self, event: AssetEvent):
        """Send an event to every connected client.

        A client that fails to receive it (for example, it just went away) is
        dropped, so one dead connection can never block the others.
        """
        # mode="json" turns the UUID and datetime into plain text
        message = event.model_dump(mode="json")

        # Loop over a copy, because we may remove connections as we go
        for connection in list(self.active_connections):
            try:
                await connection.send_json(message)
            except Exception:
                self.disconnect(connection)


manager = ConnectionManager()  # one shared instance for the whole app
ws_router = APIRouter()


@ws_router.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket):
    """WebSocket endpoint: register the client and keep the connection open."""
    await manager.connect(websocket)
    try:
        # Clients only listen. We still read in a loop to keep the connection
        # open and to find out when the client leaves.
        while True:
            await websocket.receive_text()
    except WebSocketDisconnect:
        manager.disconnect(websocket)
