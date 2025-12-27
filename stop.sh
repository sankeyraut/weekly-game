#!/bin/bash

echo "🛑 Stopping complete Leaderboard system..."

# Stop all containers
podman stop leaderboard-nginx leaderboard-api leaderboard-valkey leaderboard-postgres 2>/dev/null || true

echo "✅ All containers stopped!"
echo ""
echo "💾 Data volumes preserved:"
echo "  - leaderboard-postgres-data (PostgreSQL data)"
echo "  - leaderboard-valkey-data (Valkey data)"
echo ""
echo "🔄 To restart: ./start.sh"
echo "🗑️  To remove containers: podman rm leaderboard-nginx leaderboard-api leaderboard-valkey leaderboard-postgres"
echo "🗑️  To remove data: podman volume rm leaderboard-postgres-data leaderboard-valkey-data"
