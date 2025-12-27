#!/bin/bash

set -e

echo "🚀 Starting complete Leaderboard system with Podman..."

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

# Build Rust API with correct architecture
echo "🦀 Building Rust API..."
cargo build --release

# Create Rust API container with proper architecture handling
echo "🐳 Creating Rust API container..."
cat > Dockerfile.api << 'EOF'
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y ca-certificates && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY target/release/leaderboard-api /app/
COPY migrations /app/migrations/
RUN chmod +x /app/leaderboard-api
EXPOSE 3000
CMD ["./leaderboard-api"]
EOF

# Build for current architecture
ARCH=$(uname -m)
if [ "$ARCH" = "arm64" ]; then
    PLATFORM="linux/arm64"
else
    PLATFORM="linux/amd64"
fi

podman build --platform=$PLATFORM -f Dockerfile.api -t leaderboard-api .
rm Dockerfile.api

# Start Rust API
echo "🚀 Starting Rust API..."
podman run -d \
    --name leaderboard-api \
    --network leaderboard-net \
    --platform=$PLATFORM \
    -e DATABASE_URL=postgres://leaderboard:password@leaderboard-postgres:5432/leaderboard \
    -e REDIS_URL=redis://leaderboard-valkey:6379 \
    -e RUST_LOG=info \
    leaderboard-api

# Wait for API to start
echo "⏳ Waiting for API to start..."
sleep 5

# Start nginx web server
echo "🌐 Starting nginx web server..."
podman run -d \
    --name leaderboard-nginx \
    --network leaderboard-net \
    -p 8080:80 \
    -v $(pwd)/nginx.conf:/etc/nginx/nginx.conf:ro \
    -v $(pwd)/index.html:/usr/share/nginx/html/index.html:ro \
    nginx:alpine

echo ""
echo "✅ Complete Leaderboard system is running!"
echo "🌐 Web App: http://localhost:8080"
echo "🔗 API (via nginx): http://localhost:8080/api/"
echo "📊 Health Check: http://localhost:8080/health"
echo ""
echo "📋 Container Status:"
podman ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo ""
echo "🛑 To stop all: ./stop.sh"
