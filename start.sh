#!/bin/bash

set -e

echo "🚀 Starting Leaderboard API with existing containers..."

# Check if podman is installed
if ! command -v podman &> /dev/null; then
    echo "❌ Podman is not installed. Please install it first."
    exit 1
fi

# Create network if it doesn't exist
podman network exists leaderboard-net || podman network create leaderboard-net

# Check and start PostgreSQL (reuse existing if available)
if podman ps -a --format "{{.Names}}" | grep -q "^leaderboard-postgres$"; then
    echo "📊 Reusing existing PostgreSQL container..."
    podman start leaderboard-postgres 2>/dev/null || true
else
    echo "📊 Starting new PostgreSQL container..."
    podman run -d \
        --name leaderboard-postgres \
        --network leaderboard-net \
        -e POSTGRES_DB=leaderboard \
        -e POSTGRES_USER=leaderboard \
        -e POSTGRES_PASSWORD=password \
        -p 5432:5432 \
        -v leaderboard-postgres-data:/var/lib/postgresql/data \
        postgres:16-alpine
fi

# Check and start Valkey (reuse existing if available)
if podman ps -a --format "{{.Names}}" | grep -q "^leaderboard-valkey$"; then
    echo "⚡ Reusing existing Valkey container..."
    podman start leaderboard-valkey 2>/dev/null || true
else
    echo "⚡ Starting new Valkey container..."
    podman run -d \
        --name leaderboard-valkey \
        --network leaderboard-net \
        -p 6379:6379 \
        -v leaderboard-valkey-data:/data \
        valkey/valkey:7.2-alpine valkey-server --appendonly yes
fi

# Wait for services to be ready
echo "⏳ Waiting for services to start..."
sleep 10

# Build locally and create simple container
echo "🦀 Building Rust API locally..."
cargo build --release

# Create simple container with pre-built binary
echo "🐳 Creating API container..."
if podman ps -a --format "{{.Names}}" | grep -q "^leaderboard-api$"; then
    podman stop leaderboard-api 2>/dev/null || true
    podman rm leaderboard-api 2>/dev/null || true
fi

# Create a simple container with the binary
cat > Dockerfile.simple << 'EOF'
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY target/release/leaderboard-api /app/
COPY migrations /app/migrations
EXPOSE 3000
CMD ["./leaderboard-api"]
EOF

podman build -f Dockerfile.simple -t leaderboard-api-simple .
rm Dockerfile.simple

podman run -d \
    --name leaderboard-api \
    --network leaderboard-net \
    -e DATABASE_URL=postgres://leaderboard:password@leaderboard-postgres:5432/leaderboard \
    -e REDIS_URL=redis://leaderboard-valkey:6379 \
    -e RUST_LOG=info \
    leaderboard-api-simple

# Check and start nginx (reuse existing if available)
if podman ps -a --format "{{.Names}}" | grep -q "^leaderboard-nginx$"; then
    echo "🌐 Reusing existing nginx container..."
    podman start leaderboard-nginx 2>/dev/null || true
else
    echo "🌐 Starting nginx reverse proxy..."
    podman run -d \
        --name leaderboard-nginx \
        --network leaderboard-net \
        -p 8080:80 \
        -v $(pwd)/nginx.conf:/etc/nginx/nginx.conf:ro \
        -v $(pwd)/index.html:/usr/share/nginx/html/index.html:ro \
        nginx:alpine
fi

echo ""
echo "✅ Leaderboard system is running!"
echo "🌐 Web App: http://localhost:8080"
echo "🔗 API (direct): http://localhost:8080/api/"
echo "📊 Health Check: http://localhost:8080/api/health"
echo ""
echo "📋 Available API endpoints (via nginx):"
echo "  POST /api/scores - Submit a score"
echo "  GET /api/leaderboard/{game_id} - Get leaderboard"
echo "  GET /api/leaderboard/{game_id}/top/{limit} - Get top N scores"
echo "  GET /api/player/{player_name}/scores - Get player scores"
echo "  GET /api/games - List all games"
echo ""
echo "🛑 To stop: ./stop.sh"
