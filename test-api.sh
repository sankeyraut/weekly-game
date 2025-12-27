#!/bin/bash

echo "🧪 Testing Leaderboard API..."

API_URL="http://localhost:3000"

# Test health check
echo "1. Health Check:"
curl -s "$API_URL/health" | jq .

echo -e "\n2. Submit test scores:"
# Submit some test scores
curl -s -X POST "$API_URL/scores" \
  -H "Content-Type: application/json" \
  -d '{
    "player_name": "Alice",
    "score": 1500,
    "game_id": "speed-click",
    "metadata": {"level": 3}
  }' | jq .

curl -s -X POST "$API_URL/scores" \
  -H "Content-Type: application/json" \
  -d '{
    "player_name": "Bob",
    "score": 2000,
    "game_id": "speed-click",
    "metadata": {"level": 4}
  }' | jq .

curl -s -X POST "$API_URL/scores" \
  -H "Content-Type: application/json" \
  -d '{
    "player_name": "Charlie",
    "score": 1200,
    "game_id": "speed-click",
    "metadata": {"level": 2}
  }' | jq .

echo -e "\n3. Get leaderboard:"
curl -s "$API_URL/leaderboard/speed-click" | jq .

echo -e "\n4. Get top 2 scores:"
curl -s "$API_URL/leaderboard/speed-click/top/2" | jq .

echo -e "\n5. Get Alice's scores:"
curl -s "$API_URL/player/Alice/scores" | jq .

echo -e "\n6. List games:"
curl -s "$API_URL/games" | jq .

echo -e "\n✅ API tests completed!"
