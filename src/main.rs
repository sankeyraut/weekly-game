use axum::{
    extract::{Path, Query, State},
    http::StatusCode,
    response::Json,
    routing::{get, post},
    Router,
};
use serde::{Deserialize, Serialize};
use sqlx::{PgPool, Row};
use tower_http::cors::CorsLayer;
use uuid::Uuid;

mod leaderboard;
use leaderboard::LeaderboardService;

#[derive(Clone)]
pub struct AppState {
    db: PgPool,
    leaderboard: LeaderboardService,
}

#[derive(Serialize, Deserialize)]
pub struct ScoreSubmission {
    pub player_name: String,
    pub score: i64,
    pub game_id: String,
    pub metadata: Option<serde_json::Value>,
}

#[derive(Serialize, Deserialize)]
pub struct LeaderboardEntry {
    pub rank: i64,
    pub player_name: String,
    pub score: i64,
    pub game_id: String,
    pub submitted_at: chrono::DateTime<chrono::Utc>,
    pub metadata: Option<serde_json::Value>,
}

#[derive(Deserialize)]
pub struct LeaderboardQuery {
    pub limit: Option<i64>,
    pub offset: Option<i64>,
}

#[tokio::main]
async fn main() -> anyhow::Result<()> {
    tracing_subscriber::fmt::init();
    dotenvy::dotenv().ok();

    let database_url = std::env::var("DATABASE_URL")
        .unwrap_or_else(|_| "postgres://leaderboard:password@localhost:5432/leaderboard".to_string());
    let redis_url = std::env::var("REDIS_URL")
        .unwrap_or_else(|_| "redis://localhost:6379".to_string());

    let db = PgPool::connect(&database_url).await?;
    sqlx::migrate!("./migrations").run(&db).await?;

    let leaderboard = LeaderboardService::new(&redis_url).await?;

    let state = AppState { db, leaderboard };

    let app = Router::new()
        .route("/health", get(health_check))
        .route("/scores", post(submit_score))
        .route("/leaderboard/:game_id", get(get_leaderboard))
        .route("/leaderboard/:game_id/top/:limit", get(get_top_scores))
        .route("/player/:player_name/scores", get(get_player_scores))
        .route("/games", get(list_games))
        .layer(CorsLayer::permissive())
        .with_state(state);

    let listener = tokio::net::TcpListener::bind("0.0.0.0:3000").await?;
    tracing::info!("Leaderboard API listening on http://0.0.0.0:3000");
    
    axum::serve(listener, app).await?;
    Ok(())
}

async fn health_check() -> Json<serde_json::Value> {
    Json(serde_json::json!({"status": "healthy", "timestamp": chrono::Utc::now()}))
}

async fn submit_score(
    State(state): State<AppState>,
    Json(submission): Json<ScoreSubmission>,
) -> Result<Json<serde_json::Value>, StatusCode> {
    let score_id = Uuid::new_v4();
    let now = chrono::Utc::now();

    // Store in PostgreSQL
    sqlx::query(
        r#"
        INSERT INTO scores (id, player_name, score, game_id, submitted_at, metadata)
        VALUES ($1, $2, $3, $4, $5, $6)
        "#
    )
    .bind(score_id)
    .bind(&submission.player_name)
    .bind(submission.score)
    .bind(&submission.game_id)
    .bind(now)
    .bind(&submission.metadata)
    .execute(&state.db)
    .await
    .map_err(|_| StatusCode::INTERNAL_SERVER_ERROR)?;

    // Update Valkey leaderboard
    if let Err(_) = state.leaderboard.add_score(
        &submission.game_id,
        &submission.player_name,
        submission.score,
    ).await {
        return Err(StatusCode::INTERNAL_SERVER_ERROR);
    }

    Ok(Json(serde_json::json!({
        "id": score_id,
        "message": "Score submitted successfully"
    })))
}

async fn get_leaderboard(
    Path(game_id): Path<String>,
    Query(params): Query<LeaderboardQuery>,
    State(state): State<AppState>,
) -> Result<Json<Vec<LeaderboardEntry>>, StatusCode> {
    let limit = params.limit.unwrap_or(10).min(100);
    let offset = params.offset.unwrap_or(0);

    let rankings = state.leaderboard.get_top_scores(&game_id, limit, offset).await
        .map_err(|_| StatusCode::INTERNAL_SERVER_ERROR)?;

    let mut entries = Vec::new();
    for (rank, (player_name, score)) in rankings.into_iter().enumerate() {
        // Get additional data from PostgreSQL
        let row = sqlx::query(
            r#"
            SELECT submitted_at, metadata
            FROM scores
            WHERE player_name = $1 AND game_id = $2 AND score = $3
            ORDER BY submitted_at DESC
            LIMIT 1
            "#
        )
        .bind(&player_name)
        .bind(&game_id)
        .bind(score)
        .fetch_optional(&state.db)
        .await
        .map_err(|_| StatusCode::INTERNAL_SERVER_ERROR)?;

        if let Some(row) = row {
            entries.push(LeaderboardEntry {
                rank: (offset + rank as i64 + 1),
                player_name,
                score,
                game_id: game_id.clone(),
                submitted_at: row.get("submitted_at"),
                metadata: row.get("metadata"),
            });
        }
    }

    Ok(Json(entries))
}

async fn get_top_scores(
    Path((game_id, limit)): Path<(String, i64)>,
    State(state): State<AppState>,
) -> Result<Json<Vec<LeaderboardEntry>>, StatusCode> {
    let limit = limit.min(100);
    get_leaderboard(
        Path(game_id),
        Query(LeaderboardQuery { limit: Some(limit), offset: Some(0) }),
        State(state),
    ).await
}

async fn get_player_scores(
    Path(player_name): Path<String>,
    State(state): State<AppState>,
) -> Result<Json<Vec<LeaderboardEntry>>, StatusCode> {
    let rows = sqlx::query(
        r#"
        SELECT game_id, score, submitted_at, metadata
        FROM scores
        WHERE player_name = $1
        ORDER BY score DESC, submitted_at DESC
        LIMIT 50
        "#
    )
    .bind(&player_name)
    .fetch_all(&state.db)
    .await
    .map_err(|_| StatusCode::INTERNAL_SERVER_ERROR)?;

    let mut entries = Vec::new();
    for row in rows.iter() {
        // Get rank from Valkey
        let game_id: String = row.get("game_id");
        let rank = state.leaderboard.get_player_rank(&game_id, &player_name).await
            .unwrap_or(0);

        entries.push(LeaderboardEntry {
            rank,
            player_name: player_name.clone(),
            score: row.get("score"),
            game_id,
            submitted_at: row.get("submitted_at"),
            metadata: row.get("metadata"),
        });
    }

    Ok(Json(entries))
}

async fn list_games(
    State(state): State<AppState>,
) -> Result<Json<Vec<serde_json::Value>>, StatusCode> {
    let rows = sqlx::query(
        r#"
        SELECT game_id, COUNT(*) as score_count, MAX(score) as high_score, MAX(submitted_at) as last_activity
        FROM scores
        GROUP BY game_id
        ORDER BY last_activity DESC
        "#
    )
    .fetch_all(&state.db)
    .await
    .map_err(|_| StatusCode::INTERNAL_SERVER_ERROR)?;

    let games: Vec<serde_json::Value> = rows.into_iter().map(|row| {
        serde_json::json!({
            "game_id": row.get::<String, _>("game_id"),
            "score_count": row.get::<i64, _>("score_count"),
            "high_score": row.get::<Option<i64>, _>("high_score"),
            "last_activity": row.get::<chrono::DateTime<chrono::Utc>, _>("last_activity")
        })
    }).collect();

    Ok(Json(games))
}
