#!/bin/bash

echo "🦀 Starting Leaderboard API locally (without containers)..."

# Check if cargo is installed
if ! command -v cargo &> /dev/null; then
    echo "❌ Rust/Cargo is not installed. Please install it first."
    exit 1
fi

# Check if PostgreSQL is running
if ! nc -z localhost 5432 2>/dev/null; then
    echo "⚠️  PostgreSQL not running on localhost:5432"
    echo "   Start with: brew services start postgresql"
    echo "   Or use Docker: docker run -d --name postgres -p 5432:5432 -e POSTGRES_DB=leaderboard -e POSTGRES_USER=leaderboard -e POSTGRES_PASSWORD=password postgres:16-alpine"
fi

# Check if Redis/Valkey is running
if ! nc -z localhost 6379 2>/dev/null; then
    echo "⚠️  Redis/Valkey not running on localhost:6379"
    echo "   Start with: brew services start redis"
    echo "   Or use Docker: docker run -d --name valkey -p 6379:6379 valkey/valkey:7.2-alpine"
fi

echo "🚀 Starting Rust API server..."
echo "📊 API will be available at: http://localhost:3000"
echo "📋 Endpoints:"
echo "  GET  /health"
echo "  POST /scores"
echo "  GET  /leaderboard/{game_id}"
echo "  GET  /leaderboard/{game_id}/top/{limit}"
echo "  GET  /player/{player_name}/scores"
echo "  GET  /games"
echo ""

# Run the API
RUST_LOG=info cargo run
