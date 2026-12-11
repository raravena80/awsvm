#!/usr/bin/env bash
set -e

shell=${1:-"${TEST_SHELL:-bash}"}

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd -P)"
CODE_PATH="${TRAVIS_BUILD_DIR:-$(cd "$SCRIPT_DIR/.." && pwd -P)}"
export CODE_PATH

if ! command -v bats >/dev/null 2>&1 && [ -n "${CI:-}" ]; then
  echo "[setup] Installing bats" >&2
  if command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update && sudo apt-get install -y bats
  elif command -v brew >/dev/null 2>&1; then
    brew install bats-core
  fi
fi

if [ "$shell" = "fish" ] && ! command -v fish >/dev/null 2>&1; then
  echo "[setup] Installing fish" >&2
  if command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update && sudo apt-get install -y fish
  elif command -v brew >/dev/null 2>&1; then
    brew install fish
  fi
fi

echo "[setup] Running tests with $shell"
exec "$CODE_PATH/test/test.$shell.sh"
