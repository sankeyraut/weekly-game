#!/bin/bash

echo "🧪 Testing Leaderboard API (local)..."

API_URL="http://localhost:3000"

# Test health check
echo "1. Health Check:"
curl -s "$API_URL/health" | jq . 2>/dev/null || curl -s "$API_URL/health"

echo -e "\n2. Submit test scores:"
# Submit some test scores
curl -s -X POST "$API_URL/scores" \
  -H "Content-Type: application/json" \
  -d '{
    "player_name": "Alice",
    "score": 1500,
    "game_id": "speed-click",
    "metadata": {"level": 3}
  }' | jq . 2>/dev/null || curl -s -X POST "$API_URL/scores" \
  -H "Content-Type: application/json" \
  -d '{
    "player_name": "Alice",
    "score": 1500,
    "game_id": "speed-click",
    "metadata": {"level": 3}
  }'

curl -s -X POST "$API_URL/scores" \
  -H "Content-Type: application/json" \
  -d '{
    "player_name": "Bob",
    "score": 2000,
    "game_id": "speed-click",
    "metadata": {"level": 4}
  }' | jq . 2>/dev/null || curl -s -X POST "$API_URL/scores" \
  -H "Content-Type: application/json" \
  -d '{
    "player_name": "Bob",
    "score": 2000,
    "game_id": "speed-click",
    "metadata": {"level": 4}
  }'

echo -e "\n3. Get leaderboard:"
curl -s "$API_URL/leaderboard/speed-click" | jq . 2>/dev/null || curl -s "$API_URL/leaderboard/speed-click"

echo -e "\n4. Get top 2 scores:"
curl -s "$API_URL/leaderboard/speed-click/top/2" | jq . 2>/dev/null || curl -s "$API_URL/leaderboard/speed-click/top/2"

echo -e "\n✅ API tests completed!"
