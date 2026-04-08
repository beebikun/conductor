#!/usr/bin/env bash
# Pre-commit hook: scan staged changes for secrets using gitleaks.
# Install: ln -sf ../../scripts/pre-commit-secrets.sh .git/hooks/pre-commit
#   (or for worktrees: point the shared .git/hooks/pre-commit here)
#
# Requires: brew install gitleaks
# Override: SKIP_SECRET_SCAN=1 git commit ...

set -euo pipefail

if [ "${SKIP_SECRET_SCAN:-0}" = "1" ]; then
    echo "[pre-commit] Secret scan skipped (SKIP_SECRET_SCAN=1)"
    exit 0
fi

if ! command -v gitleaks &>/dev/null; then
    echo "[pre-commit] gitleaks not found — install with: brew install gitleaks"
    echo "[pre-commit] Skipping secret scan."
    exit 0
fi

gitleaks protect --staged --verbose
