use redis::{AsyncCommands, Client};
use anyhow::Result;

#[derive(Clone)]
pub struct LeaderboardService {
    client: Client,
}

impl LeaderboardService {
    pub async fn new(redis_url: &str) -> Result<Self> {
        let client = Client::open(redis_url)?;
        Ok(Self { client })
    }

    pub async fn add_score(&self, game_id: &str, player_name: &str, score: i64) -> Result<()> {
        let mut conn = self.client.get_multiplexed_async_connection().await?;
        let key = format!("leaderboard:{}", game_id);
        
        // Add to sorted set (higher scores = better rank)
        conn.zadd::<_, _, _, ()>(&key, player_name, score).await?;
        
        // Set expiry for cleanup (optional - 30 days)
        conn.expire::<_, ()>(&key, 30 * 24 * 3600).await?;
        
        Ok(())
    }

    pub async fn get_top_scores(&self, game_id: &str, limit: i64, offset: i64) -> Result<Vec<(String, i64)>> {
        let mut conn = self.client.get_multiplexed_async_connection().await?;
        let key = format!("leaderboard:{}", game_id);
        
        // Get top scores in descending order
        let results: Vec<(String, i64)> = conn
            .zrevrange_withscores(&key, offset as isize, (offset + limit - 1) as isize)
            .await?;
        
        Ok(results)
    }

    pub async fn get_player_rank(&self, game_id: &str, player_name: &str) -> Result<i64> {
        let mut conn = self.client.get_multiplexed_async_connection().await?;
        let key = format!("leaderboard:{}", game_id);
        
        // Get rank (0-based, so add 1)
        let rank: Option<i64> = conn.zrevrank(&key, player_name).await?;
        Ok(rank.map(|r| r + 1).unwrap_or(0))
    }
}
