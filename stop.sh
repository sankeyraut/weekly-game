#!/bin/bash

echo "🛑 Stopping Leaderboard API..."

# Stop containers
podman stop leaderboard-api leaderboard-postgres leaderboard-valkey 2>/dev/null || true

# Remove containers
podman rm leaderboard-api leaderboard-postgres leaderboard-valkey 2>/dev/null || true

echo "✅ Leaderboard API stopped!"
echo ""
echo "💾 Data volumes preserved:"
echo "  - leaderboard-postgres-data"
echo "  - leaderboard-valkey-data"
echo ""
echo "🗑️  To remove all data: podman volume rm leaderboard-postgres-data leaderboard-valkey-data"
