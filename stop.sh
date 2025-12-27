#!/bin/bash

echo "🛑 Stopping complete Leaderboard system..."

# Stop Rust API process
if [ -f .api.pid ]; then
    API_PID=$(cat .api.pid)
    echo "🦀 Stopping Rust API (PID: $API_PID)..."
    kill $API_PID 2>/dev/null || true
    rm -f .api.pid
fi

# Kill any remaining leaderboard-api processes
echo "🔍 Checking for remaining API processes..."
pkill -f "leaderboard-api" 2>/dev/null || true
pkill -f "cargo run" 2>/dev/null || true

# Wait a moment for processes to terminate
sleep 2

# Stop all containers
echo "🐳 Stopping containers..."
podman stop leaderboard-nginx leaderboard-valkey leaderboard-postgres 2>/dev/null || true

echo "✅ All services stopped!"
echo ""
echo "💾 Data volumes preserved:"
echo "  - leaderboard-postgres-data (PostgreSQL data)"
echo "  - leaderboard-valkey-data (Valkey data)"
echo ""
echo "🔄 To restart: ./start.sh"
echo "🗑️  To remove containers: podman rm leaderboard-nginx leaderboard-valkey leaderboard-postgres"
echo "🗑️  To remove data: podman volume rm leaderboard-postgres-data leaderboard-valkey-data"
