#!/bin/bash

echo "🛑 Stopping Leaderboard system..."

# Stop containers
podman stop leaderboard-nginx leaderboard-api leaderboard-postgres leaderboard-valkey 2>/dev/null || true

echo "✅ Leaderboard system stopped!"
echo ""
echo "💾 Containers and data preserved for reuse:"
echo "  - leaderboard-postgres (with leaderboard-postgres-data volume)"
echo "  - leaderboard-valkey (with leaderboard-valkey-data volume)"
echo "  - leaderboard-api (image cached)"
echo "  - leaderboard-nginx"
echo ""
echo "🔄 Next ./start.sh will reuse existing containers"
echo "🗑️  To remove all: podman rm leaderboard-nginx leaderboard-api leaderboard-postgres leaderboard-valkey"
