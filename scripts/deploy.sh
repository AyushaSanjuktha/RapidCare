#!/usr/bin/env bash
# RapidCare — Production Deployment Script
# Usage: ./scripts/deploy.sh [local|render|docker]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
TARGET="${1:-local}"

echo "=== RapidCare Production Deploy ==="
echo "Target: $TARGET"

case "$TARGET" in
  local)
    echo "Building backend and frontend locally..."
    # Build backend Docker image
    docker build -f "$PROJECT_ROOT/Dockerfile.backend" -t rapidcare-backend:latest "$PROJECT_ROOT"
    # Build frontend Docker image
    docker build -f "$PROJECT_ROOT/Dockerfile.frontend" -t rapidcare-frontend:latest "$PROJECT_ROOT"
    echo "Build complete. Run with: docker-compose up"
    ;;

  docker)
    echo "Starting production stack with docker-compose..."
    cd "$PROJECT_ROOT"
    docker-compose up -d --build
    echo "Stack is running."
    echo "  Backend:  http://localhost:8000"
    echo "  Frontend: http://localhost:80"
    ;;

  render)
    echo "Deploying to Render.com..."
    echo "Push your code to GitHub and connect the repo to Render."
    echo "Render will auto-detect render.yaml and deploy both services."
    echo ""
    echo "Required environment variables (set in Render dashboard):"
    echo "  - SUPABASE_URL"
    echo "  - SUPABASE_KEY"
    echo "  - OPENROUTESERVICE_API_KEY"
    ;;

  *)
    echo "Unknown target: $TARGET"
    echo "Usage: ./scripts/deploy.sh [local|render|docker]"
    exit 1
    ;;
esac
