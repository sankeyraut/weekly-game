#!/bin/bash

echo "🌐 Starting Simple Web Server (no containers)..."

# Check if python3 is available
if command -v python3 &> /dev/null; then
    echo "🐍 Starting Python HTTP server on port 8080..."
    echo "📱 Web App: http://localhost:8080"
    echo "🎮 Open your browser and go to: http://localhost:8080"
    echo ""
    echo "⚠️  Note: Leaderboard won't work without backend API"
    echo "   To run full system, install podman or use ./run-local.sh"
    echo ""
    python3 -m http.server 8080
elif command -v python &> /dev/null; then
    echo "🐍 Starting Python HTTP server on port 8080..."
    echo "📱 Web App: http://localhost:8080"
    echo "🎮 Open your browser and go to: http://localhost:8080"
    echo ""
    echo "⚠️  Note: Leaderboard won't work without backend API"
    echo "   To run full system, install podman or use ./run-local.sh"
    echo ""
    python -m SimpleHTTPServer 8080
elif command -v node &> /dev/null; then
    echo "📦 Starting Node.js server on port 8080..."
    echo "📱 Web App: http://localhost:8080"
    echo "🎮 Open your browser and go to: http://localhost:8080"
    echo ""
    echo "⚠️  Note: Leaderboard won't work without backend API"
    echo "   To run full system, install podman or use ./run-local.sh"
    echo ""
    npx serve -p 8080 .
else
    echo "❌ No web server available. Please install:"
    echo "   - Python 3: python3 -m http.server 8080"
    echo "   - Node.js: npx serve -p 8080 ."
    echo "   - Or just open index.html directly in your browser"
fi
