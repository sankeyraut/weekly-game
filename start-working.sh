#!/bin/bash

set -e

echo "🚀 Starting Leaderboard system (API on host)..."

# Stop any existing containers
podman stop leaderboard-nginx leaderboard-api 2>/dev/null || true

# Start databases (PostgreSQL and Valkey are already running)
echo "📊 Database containers are running"

# Update nginx config to point to host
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

# Start nginx
echo "🌐 Starting nginx..."
podman run -d \
    --name leaderboard-nginx \
    --add-host=host.containers.internal:host-gateway \
    -p 8080:80 \
    -v $(pwd)/nginx-host.conf:/etc/nginx/nginx.conf:ro \
    -v $(pwd)/index.html:/usr/share/nginx/html/index.html:ro \
    nginx:alpine

# Start API on host
echo "🦀 Starting Rust API on host..."
export DATABASE_URL=postgres://leaderboard:password@localhost:5432/leaderboard
export REDIS_URL=redis://localhost:6379
export RUST_LOG=info

# Run API in background
cargo run &
API_PID=$!

echo ""
echo "✅ Leaderboard system is running!"
echo "🌐 Web App: http://localhost:8080"
echo "🔗 API: http://localhost:3000"
echo "📊 Health: http://localhost:8080/health"
echo ""
echo "Press Ctrl+C to stop..."

# Cleanup function
cleanup() {
    echo "🛑 Stopping system..."
    kill $API_PID 2>/dev/null || true
    podman stop leaderboard-nginx 2>/dev/null || true
    rm -f nginx-host.conf
    exit 0
}

trap cleanup INT
wait $API_PID
