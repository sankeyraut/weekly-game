#!/bin/bash

set -e

echo "🚀 Starting Leaderboard API with Podman..."

# Check if podman is installed
if ! command -v podman &> /dev/null; then
    echo "❌ Podman is not installed. Please install it first."
    exit 1
fi

# Check if podman-compose is available
if ! command -v podman-compose &> /dev/null; then
    echo "⚠️  podman-compose not found, using podman directly..."
    
    # Create network if it doesn't exist
    podman network exists leaderboard-net || podman network create leaderboard-net
    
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
    
    # Wait for services to be ready
    echo "⏳ Waiting for services to start..."
    sleep 10
    
    # Build and run the API
    echo "🦀 Building Rust API..."
    podman build -t leaderboard-api .
    
    echo "🌐 Starting API server..."
    podman run -d \
        --name leaderboard-api \
        --network leaderboard-net \
        -e DATABASE_URL=postgres://leaderboard:password@leaderboard-postgres:5432/leaderboard \
        -e REDIS_URL=redis://leaderboard-valkey:6379 \
        -e RUST_LOG=info \
        -p 3000:3000 \
        leaderboard-api
else
    # Use podman-compose
    echo "🐳 Using podman-compose..."
    podman-compose up -d --build
fi

echo ""
echo "✅ Leaderboard API is running!"
echo "🌐 API URL: http://localhost:3000"
echo "📊 Health Check: http://localhost:3000/health"
echo ""
echo "📋 Available endpoints:"
echo "  POST /scores - Submit a score"
echo "  GET /leaderboard/{game_id} - Get leaderboard"
echo "  GET /leaderboard/{game_id}/top/{limit} - Get top N scores"
echo "  GET /player/{player_name}/scores - Get player scores"
echo "  GET /games - List all games"
echo ""
echo "🛑 To stop: ./stop.sh"
