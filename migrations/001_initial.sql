-- Create scores table
CREATE TABLE IF NOT EXISTS scores (
    id UUID PRIMARY KEY,
    player_name VARCHAR(255) NOT NULL,
    score BIGINT NOT NULL,
    game_id VARCHAR(255) NOT NULL,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    metadata JSONB,
    
    -- Indexes for performance
    CONSTRAINT scores_score_check CHECK (score >= 0)
);

-- Indexes for efficient queries
CREATE INDEX IF NOT EXISTS idx_scores_game_id ON scores(game_id);
CREATE INDEX IF NOT EXISTS idx_scores_player_name ON scores(player_name);
CREATE INDEX IF NOT EXISTS idx_scores_game_score ON scores(game_id, score DESC);
CREATE INDEX IF NOT EXISTS idx_scores_submitted_at ON scores(submitted_at DESC);

-- Composite index for leaderboard queries
CREATE INDEX IF NOT EXISTS idx_scores_leaderboard ON scores(game_id, score DESC, submitted_at DESC);
