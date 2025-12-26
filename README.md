# Speed Click Game

A progressive web-based reaction game with multiple difficulty levels. Click targets as fast as possible to advance through increasingly challenging stages!

## How to Play

1. Click the "Start Game" button
2. Targets will appear randomly on the screen
3. Click each target as quickly as possible
4. Each level has a score target to advance (30 seconds per level)
5. **Miss the target score = Game Over!**
6. Levels get harder: smaller targets, faster spawning, shorter lifespan
7. Complete all 7 levels to win!

## Level Progression

- **Level 1**: 500 points needed, 50px targets, 2s lifespan
- **Level 2**: 800 points needed, 45px targets, 1.8s lifespan  
- **Level 3**: 1200 points needed, 40px targets, 1.6s lifespan
- **Level 4**: 1800 points needed, 35px targets, 1.4s lifespan
- **Level 5**: 2500 points needed, 30px targets, 1.2s lifespan
- **Level 6**: 3500 points needed, 25px targets, 1s lifespan
- **Level 7**: 5000 points needed, 20px targets, 0.8s lifespan

## Scoring System

- Base points: 100 per target × level multiplier
- Speed bonus: +50 for <500ms, +100 for <300ms
- Progress tracked per level with visual progress bar

## Technology Stack

- Frontend: HTML5, CSS3, Vanilla JavaScript
- Backend: AWS Lambda (Rust) + API Gateway
- Database: DynamoDB
- Hosting: S3 + CloudFront
