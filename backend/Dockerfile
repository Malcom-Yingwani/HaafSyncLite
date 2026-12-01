FROM python:3.12-slim

WORKDIR /app

# Install dependencies first: Docker caches this layer, so rebuilds are fast
# unless requirements.txt changes.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Then copy the application code
COPY app ./app

# The SQLite file lives in /data so docker compose can keep it in a volume
ENV DATABASE_PATH=/data/haafsync.db
RUN mkdir -p /data

EXPOSE 8000

# One worker on purpose: the WebSocket connection list is held in memory,
# so several worker processes would not see each other's clients.
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
