# Leaderboard API

A high-performance web-based leaderboard API built with Rust, using Valkey for real-time rankings and PostgreSQL for persistent storage.

## Features

### Core Leaderboard Functionality
- **Submit Scores**: POST scores with player name, game ID, and metadata
- **Real-time Rankings**: Valkey-powered sorted sets for instant leaderboard updates
- **Persistent Storage**: PostgreSQL for reliable data persistence
- **Multi-game Support**: Separate leaderboards per game ID
- **Player History**: Track all scores for individual players
- **Flexible Queries**: Pagination, top-N, and player-specific endpoints

### API Endpoints

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/health` | Health check |
| POST | `/scores` | Submit a new score |
| GET | `/leaderboard/{game_id}` | Get leaderboard with pagination |
| GET | `/leaderboard/{game_id}/top/{limit}` | Get top N scores |
| GET | `/player/{player_name}/scores` | Get all scores for a player |
| GET | `/games` | List all games with statistics |

### Technology Stack
- **Backend**: Rust with Axum web framework
- **Ranking**: Valkey (Redis-compatible) for sorted sets
- **Persistence**: PostgreSQL with optimized indexes
- **Web Server**: nginx reverse proxy
- **Containerization**: Podman with reusable containers
- **Migrations**: SQLx for database schema management

## Quick Start

### Prerequisites
- Podman installed
- curl and jq for testing (optional)

### 1. Start the Services
```bash
./start.sh
```

This will:
- **Reuse existing containers** if available (PostgreSQL, Valkey, API, nginx)
- Start PostgreSQL container with persistent volume
- Start Valkey container with persistent volume  
- Build and start the Rust API server
- Start nginx reverse proxy serving the web app
- Run database migrations automatically

### 2. Access the Application
- **Web App**: http://localhost:8080
- **API**: http://localhost:8080/api/
- **Health Check**: http://localhost:8080/health

### 3. Test the API
```bash
./test-api.sh
```

### 4. Stop the Services
```bash
./stop.sh
```

## Usage Examples

### Submit a Score
```bash
curl -X POST http://localhost:8080/api/scores \
  -H "Content-Type: application/json" \
  -d '{
    "player_name": "Alice",
    "score": 1500,
    "game_id": "speed-click",
    "metadata": {"level": 3, "time": 30}
  }'
```

### Get Leaderboard
```bash
curl http://localhost:8080/api/leaderboard/speed-click?limit=10&offset=0
```

### Get Top 5 Scores
```bash
curl http://localhost:8080/api/leaderboard/speed-click/top/5
```

## Architecture

### Data Flow
1. **Score Submission**: Stored in both PostgreSQL (persistence) and Valkey (ranking)
2. **Leaderboard Queries**: Fast retrieval from Valkey sorted sets
3. **Player History**: Detailed queries from PostgreSQL with metadata
4. **Game Statistics**: Aggregated from PostgreSQL

### Performance Features
- **Valkey Sorted Sets**: O(log N) insertions and range queries
- **PostgreSQL Indexes**: Optimized for leaderboard and player queries
- **Connection Pooling**: Efficient database connections
- **CORS Support**: Ready for web frontend integration

### Container Reuse
- **Persistent Volumes**: Data survives container restarts
- **Named Containers**: Easy management and reuse
- **Health Checks**: Ensures services are ready before API starts
- **Network Isolation**: Secure inter-container communication

## Development

### Run Locally (without containers)
```bash
# Option 1: Use local services
brew services start postgresql redis
./run-local.sh

# Option 2: Use Docker for databases only
docker run -d --name postgres -p 5432:5432 -e POSTGRES_DB=leaderboard -e POSTGRES_USER=leaderboard -e POSTGRES_PASSWORD=password postgres:16-alpine
docker run -d --name valkey -p 6379:6379 valkey/valkey:7.2-alpine
cargo run

# Test local API
./test-local.sh
```

### Database Migrations
Migrations run automatically on startup, or manually with:
```bash
sqlx migrate run --database-url postgres://leaderboard:password@localhost:5432/leaderboard
```

## Configuration

Environment variables (see `.env`):
- `DATABASE_URL`: PostgreSQL connection string
- `REDIS_URL`: Valkey/Redis connection string  
- `RUST_LOG`: Logging level (info, debug, etc.)

## Monitoring

- **Health Endpoint**: `/health` returns service status
- **Logs**: Container logs via `podman logs leaderboard-api`
- **Metrics**: Built-in tracing for request monitoring
