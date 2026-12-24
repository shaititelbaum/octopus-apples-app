#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> Cleaning previous containers and volumes for a fresh from-scratch run..."
docker compose down -v --remove-orphans

echo "==> Building and starting stack..."
docker compose up -d --build --wait

echo "==> Stack is healthy and ready at http://localhost:8080"
docker compose ps
