#!/bin/bash

set -e

echo "🚀 Starting Leaderboard system (hybrid approach)..."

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
sleep 5

# Start nginx for web app
echo "🌐 Starting nginx for web app..."
if podman ps -a --format "{{.Names}}" | grep -q "^leaderboard-nginx$"; then
    podman stop leaderboard-nginx 2>/dev/null || true
    podman rm leaderboard-nginx 2>/dev/null || true
fi

# Create nginx config for API on host
cat > nginx-host.conf << 'EOF'
events {
    worker_connections 1024;
}

http {
    include /etc/nginx/mime.types;
    default_type application/octet-stream;

    upstream api_backend {
        server host.containers.internal:3000;
    }

    server {
        listen 80;
        server_name localhost;

        location / {
            root /usr/share/nginx/html;
            index index.html;
            try_files $uri $uri/ /index.html;
        }

        location /api/ {
            rewrite ^/api/(.*)$ /$1 break;
            proxy_pass http://api_backend;
            proxy_set_header Host $host;
            proxy_set_header X-Real-IP $remote_addr;
            proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
            
            add_header Access-Control-Allow-Origin *;
            add_header Access-Control-Allow-Methods "GET, POST, OPTIONS";
            add_header Access-Control-Allow-Headers "Content-Type";
            
            if ($request_method = 'OPTIONS') {
                add_header Access-Control-Allow-Origin *;
                add_header Access-Control-Allow-Methods "GET, POST, OPTIONS";
                add_header Access-Control-Allow-Headers "Content-Type";
                add_header Content-Length 0;
                add_header Content-Type text/plain;
                return 204;
            }
        }

        location /health {
            proxy_pass http://api_backend/health;
        }
    }
}
EOF

podman run -d \
    --name leaderboard-nginx \
    --add-host=host.containers.internal:host-gateway \
    -p 8080:80 \
    -v $(pwd)/nginx-host.conf:/etc/nginx/nginx.conf:ro \
    -v $(pwd)/index.html:/usr/share/nginx/html/index.html:ro \
    nginx:alpine

rm nginx-host.conf

echo ""
echo "🦀 Starting Rust API on host..."
echo "📊 API will run on: http://localhost:3000"
echo "🌐 Web App: http://localhost:8080"
echo ""

# Set environment variables and run API
export DATABASE_URL=postgres://leaderboard:password@localhost:5432/leaderboard
export REDIS_URL=redis://localhost:6379
export RUST_LOG=info

# Run the API in the background
cargo run &
API_PID=$!

echo "✅ System started!"
echo "🌐 Web App: http://localhost:8080"
echo "🔗 API: http://localhost:3000"
echo ""
echo "Press Ctrl+C to stop..."

# Wait for interrupt
trap "echo 'Stopping...'; kill $API_PID 2>/dev/null; podman stop leaderboard-nginx 2>/dev/null; exit" INT
wait $API_PID
