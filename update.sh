#!/usr/bin/env bash
# update.sh — collab-with-ai 업데이트 스크립트
#
# git pull 후 install.sh --force 자동 실행

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

echo "📥 최신 버전 가져오는 중..."
git pull --ff-only

NEW_VERSION=$(cat VERSION)
echo "버전: $NEW_VERSION"
echo

./install.sh --force "$@"
