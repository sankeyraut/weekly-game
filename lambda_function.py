import json
import boto3
from decimal import Decimal
from datetime import datetime
import uuid

dynamodb = boto3.resource('dynamodb')
table = dynamodb.Table('SpeedClickScores')

def lambda_handler(event, context):
    headers = {
        'Content-Type': 'application/json',
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type'
    }
    
    if event['httpMethod'] == 'OPTIONS':
        return {
            'statusCode': 200,
            'headers': headers,
            'body': ''
        }
    
    try:
        if event['httpMethod'] == 'POST':
            return submit_score(event, headers)
        elif event['httpMethod'] == 'GET':
            return get_leaderboard(headers)
        else:
            return {
                'statusCode': 405,
                'headers': headers,
                'body': json.dumps({'error': 'Method not allowed'})
            }
    except Exception as e:
        return {
            'statusCode': 500,
            'headers': headers,
            'body': json.dumps({'error': str(e)})
        }

def submit_score(event, headers):
    body = json.loads(event['body'])
    
    # Validate input
    if not body.get('name') or not isinstance(body.get('score'), int):
        return {
            'statusCode': 400,
            'headers': headers,
            'body': json.dumps({'error': 'Invalid input'})
        }
    
    # Store score
    table.put_item(
        Item={
            'id': str(uuid.uuid4()),
            'name': body['name'][:20],  # Limit name length
            'score': Decimal(body['score']),
            'timestamp': body.get('timestamp', datetime.utcnow().isoformat())
        }
    )
    
    return {
        'statusCode': 200,
        'headers': headers,
        'body': json.dumps({'message': 'Score submitted successfully'})
    }

def get_leaderboard(headers):
    response = table.scan()
    items = response['Items']
    
    # Sort by score descending
    sorted_scores = sorted(items, key=lambda x: int(x['score']), reverse=True)
    
    # Convert Decimal to int for JSON serialization
    leaderboard = []
    for item in sorted_scores[:10]:
        leaderboard.append({
            'name': item['name'],
            'score': int(item['score']),
            'timestamp': item['timestamp']
        })
    
    return {
        'statusCode': 200,
        'headers': headers,
        'body': json.dumps(leaderboard)
    }
