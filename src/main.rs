use lambda_runtime::{run, service_fn, Error, LambdaEvent};
use aws_sdk_dynamodb::{Client, types::AttributeValue};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::collections::HashMap;
use uuid::Uuid;
use chrono::Utc;

#[derive(Deserialize)]
struct ScoreRequest {
    name: String,
    score: i32,
    level: Option<i32>,
    timestamp: Option<String>,
}

#[derive(Serialize)]
struct ScoreResponse {
    name: String,
    score: i32,
    level: i32,
    timestamp: String,
}

async fn function_handler(event: LambdaEvent<Value>) -> Result<Value, Error> {
    let headers = json!({
        "Content-Type": "application/json",
        "Access-Control-Allow-Origin": "*",
        "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
        "Access-Control-Allow-Headers": "Content-Type"
    });

    let http_method = event.payload["httpMethod"].as_str().unwrap_or("");
    
    if http_method == "OPTIONS" {
        return Ok(json!({
            "statusCode": 200,
            "headers": headers,
            "body": ""
        }));
    }

    let config = aws_config::load_from_env().await;
    let client = Client::new(&config);

    match http_method {
        "POST" => submit_score(event.payload, &client, headers).await,
        "GET" => get_leaderboard(&client, headers).await,
        _ => Ok(json!({
            "statusCode": 405,
            "headers": headers,
            "body": json!({"error": "Method not allowed"}).to_string()
        }))
    }
}

async fn submit_score(payload: Value, client: &Client, headers: Value) -> Result<Value, Error> {
    let body_str = payload["body"].as_str().unwrap_or("{}");
    let score_req: ScoreRequest = match serde_json::from_str(body_str) {
        Ok(req) => req,
        Err(_) => return Ok(json!({
            "statusCode": 400,
            "headers": headers,
            "body": json!({"error": "Invalid input"}).to_string()
        }))
    };

    if score_req.name.is_empty() {
        return Ok(json!({
            "statusCode": 400,
            "headers": headers,
            "body": json!({"error": "Invalid input"}).to_string()
        }));
    }

    let id = Uuid::new_v4().to_string();
    let timestamp = score_req.timestamp.unwrap_or_else(|| Utc::now().to_rfc3339());
    let name = score_req.name.chars().take(20).collect::<String>();
    let level = score_req.level.unwrap_or(1);

    let mut item = HashMap::new();
    item.insert("id".to_string(), AttributeValue::S(id));
    item.insert("name".to_string(), AttributeValue::S(name));
    item.insert("score".to_string(), AttributeValue::N(score_req.score.to_string()));
    item.insert("level".to_string(), AttributeValue::N(level.to_string()));
    item.insert("timestamp".to_string(), AttributeValue::S(timestamp));

    client
        .put_item()
        .table_name("SpeedClickScores")
        .set_item(Some(item))
        .send()
        .await?;

    Ok(json!({
        "statusCode": 200,
        "headers": headers,
        "body": json!({"message": "Score submitted successfully"}).to_string()
    }))
}

async fn get_leaderboard(client: &Client, headers: Value) -> Result<Value, Error> {
    let response = client
        .scan()
        .table_name("SpeedClickScores")
        .send()
        .await?;

    let mut scores: Vec<ScoreResponse> = Vec::new();
    
    if let Some(items) = response.items {
        for item in items {
            if let (Some(name), Some(score), Some(level), Some(timestamp)) = (
                item.get("name").and_then(|v| v.as_s().ok()),
                item.get("score").and_then(|v| v.as_n().ok().and_then(|s| s.parse::<i32>().ok())),
                item.get("level").and_then(|v| v.as_n().ok().and_then(|s| s.parse::<i32>().ok())),
                item.get("timestamp").and_then(|v| v.as_s().ok())
            ) {
                scores.push(ScoreResponse {
                    name: name.clone(),
                    score,
                    level,
                    timestamp: timestamp.clone(),
                });
            }
        }
    }

    scores.sort_by(|a, b| b.score.cmp(&a.score));
    scores.truncate(10);

    Ok(json!({
        "statusCode": 200,
        "headers": headers,
        "body": serde_json::to_string(&scores)?
    }))
}

#[tokio::main]
async fn main() -> Result<(), Error> {
    run(service_fn(function_handler)).await
}
