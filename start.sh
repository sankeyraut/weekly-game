#!/bin/bash

set -e

echo "🚀 Starting complete Leaderboard system..."

# Check if podman is installed
if ! command -v podman &> /dev/null; then
    echo "❌ Podman is not installed. Please install it first."
    exit 1
fi

# Create network if it doesn't exist
podman network exists leaderboard-net || podman network create leaderboard-net

# Stop and remove existing containers to start fresh
echo "🧹 Cleaning up existing containers..."
podman stop leaderboard-nginx leaderboard-api leaderboard-valkey leaderboard-postgres 2>/dev/null || true
podman rm leaderboard-nginx leaderboard-api leaderboard-valkey leaderboard-postgres 2>/dev/null || true

# Start PostgreSQL
echo "📊 Starting PostgreSQL..."
podman run -d \
    --name leaderboard-postgres \
    --network leaderboard-net \
    -e POSTGRES_DB=leaderboard \
    -e POSTGRES_USER=leaderboard \
    -e POSTGRES_PASSWORD=password \
    -p 5432:5432 \
    -v leaderboard-postgres-data:/var/lib/postgresql/data \
    postgres:16-alpine

# Start Valkey
echo "⚡ Starting Valkey..."
podman run -d \
    --name leaderboard-valkey \
    --network leaderboard-net \
    -p 6379:6379 \
    -v leaderboard-valkey-data:/data \
    valkey/valkey:7.2-alpine valkey-server --appendonly yes

# Wait for databases to be ready
echo "⏳ Waiting for databases to start..."
sleep 10

# Start nginx web server with host gateway for API access
echo "🌐 Starting nginx web server..."
podman run -d \
    --name leaderboard-nginx \
    --add-host=host.containers.internal:host-gateway \
    -p 8080:80 \
    -v $(pwd)/nginx-host.conf:/etc/nginx/nginx.conf:ro \
    -v $(pwd)/index.html:/usr/share/nginx/html/index.html:ro \
    nginx:alpine

# Start Rust API on host
echo "🦀 Starting Rust API on host..."

# Check if port 3000 is already in use
if lsof -i :3000 >/dev/null 2>&1; then
    echo "⚠️  Port 3000 is in use, killing existing processes..."
    pkill -f "leaderboard-api" 2>/dev/null || true
    pkill -f "cargo run" 2>/dev/null || true
    sleep 2
fi

export DATABASE_URL=postgres://leaderboard:password@localhost:5432/leaderboard
export REDIS_URL=redis://localhost:6379
export RUST_LOG=info

# Run API in background and save PID
cargo run &
API_PID=$!
echo $API_PID > .api.pid

echo ""
echo "✅ Complete Leaderboard system is running!"
echo "🌐 Web App: http://localhost:8080"
echo "🔗 API Health: http://localhost:8080/health"
echo "📊 Direct API: http://localhost:3000"
echo ""
echo "📋 Container Status:"
podman ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo ""
echo "🛑 To stop: ./stop.sh"
