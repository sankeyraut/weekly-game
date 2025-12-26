#!/bin/bash

# Speed Click Game Deployment Script

set -e

echo "🎮 Deploying Speed Click Game..."

# Check if AWS CLI is installed
if ! command -v aws &> /dev/null; then
    echo "❌ AWS CLI is not installed. Please install it first."
    exit 1
fi

# Check if SAM CLI is installed
if ! command -v sam &> /dev/null; then
    echo "❌ SAM CLI is not installed. Please install it first."
    exit 1
fi

# Check if Rust is installed
if ! command -v cargo &> /dev/null; then
    echo "❌ Rust is not installed. Please install it first."
    exit 1
fi

# Add musl target if not present
rustup target add x86_64-unknown-linux-musl

# Set variables
STACK_NAME="speed-click-game"
BUCKET_NAME="speed-click-game-$(date +%s)"
REGION=${AWS_DEFAULT_REGION:-us-east-1}

echo "🦀 Building Rust Lambda..."
./build.sh

echo "📦 Building SAM application..."
sam build

echo "🚀 Deploying infrastructure..."
sam deploy \
    --stack-name $STACK_NAME \
    --parameter-overrides BucketName=$BUCKET_NAME \
    --capabilities CAPABILITY_IAM \
    --region $REGION \
    --confirm-changeset

echo "📊 Getting API Gateway URL..."
API_URL=$(aws cloudformation describe-stacks \
    --stack-name $STACK_NAME \
    --query 'Stacks[0].Outputs[?OutputKey==`ApiUrl`].OutputValue' \
    --output text \
    --region $REGION)

echo "🔧 Updating HTML with API URL..."
sed -i.bak "s|https://your-api-gateway-url|$API_URL|g" index.html

echo "📤 Uploading website to S3..."
aws s3 cp index.html s3://$BUCKET_NAME/ --region $REGION

echo "🌐 Getting website URL..."
WEBSITE_URL=$(aws cloudformation describe-stacks \
    --stack-name $STACK_NAME \
    --query 'Stacks[0].Outputs[?OutputKey==`WebsiteUrl`].OutputValue' \
    --output text \
    --region $REGION)

echo ""
echo "✅ Deployment complete!"
echo "🎮 Game URL: https://$WEBSITE_URL"
echo "🔗 API URL: $API_URL"
echo ""
echo "Note: CloudFront distribution may take 10-15 minutes to fully deploy."
