#!/usr/bin/env bash
# Fetch Pokémon Showdown at a pinned commit, add the B6P3 format, install the
# rlspawn chat plugin, and build it.
#
# Usage (from the repo root):
#     bash showdown/setup_showdown.sh
#
# Options (environment variables):
#     SHOWDOWN_DIR   where to put the simulator   (default: showdown/pokemon-showdown)
#     SHOWDOWN_REPO  git URL or local path to clone (default: the official repo)
#     SKIP_BUILD=1   apply changes but skip npm install / build
#
# Pokémon Showdown is MIT licensed (c) Guangcong Luo and contributors:
# https://github.com/smogon/pokemon-showdown
set -euo pipefail

SHOWDOWN_COMMIT="1242c1e2d9763ba5b85d33f13aecb89bae19ae3d"
HERE="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$HERE/.." && pwd)"
SHOWDOWN_DIR="${SHOWDOWN_DIR:-$HERE/pokemon-showdown}"
SHOWDOWN_REPO="${SHOWDOWN_REPO:-https://github.com/smogon/pokemon-showdown.git}"
PLUGIN="$REPO_ROOT/agent/pokemon-showdown/server/chat-plugins/rlspawn.ts"

# 1. Get the simulator at the pinned commit (only that commit's history).
if [ ! -d "$SHOWDOWN_DIR/.git" ]; then
    echo "Fetching Pokémon Showdown @ ${SHOWDOWN_COMMIT:0:7} ..."
    git init -q "$SHOWDOWN_DIR"
    git -C "$SHOWDOWN_DIR" remote add origin "$SHOWDOWN_REPO"
fi
git -C "$SHOWDOWN_DIR" fetch -q --depth 1 origin "$SHOWDOWN_COMMIT"
git -C "$SHOWDOWN_DIR" checkout -q --force "$SHOWDOWN_COMMIT"

# 2. Add the B6P3 format (skip if it's already there).
if git -C "$SHOWDOWN_DIR" apply --check "$HERE/b6p3-format.patch" 2>/dev/null; then
    git -C "$SHOWDOWN_DIR" apply "$HERE/b6p3-format.patch"
    echo "Added format: [Gen 9 Champions] Random Battle (B6P3)"
elif grep -q "Random Battle (B6P3)" "$SHOWDOWN_DIR/config/formats.ts"; then
    echo "B6P3 format already present."
else
    echo "ERROR: b6p3-format.patch does not apply to this Showdown checkout." >&2
    exit 1
fi

# 3. Install the rlspawn chat plugin that ships with ps-ppo.
if [ -f "$PLUGIN" ]; then
    cp "$PLUGIN" "$SHOWDOWN_DIR/server/chat-plugins/rlspawn.ts"
    echo "Installed rlspawn chat plugin."
else
    echo "WARNING: $PLUGIN not found; rollout workers need it." >&2
fi

CONFIG="$SHOWDOWN_DIR/config/config-example.js" "$CONFIG"
sed -i.bak 's/^exports.repl = true;/exports.repl = false;/'
"$CONFIG" && rm -f "$CONFIG.bak"


# 4. Build.
if [ "${SKIP_BUILD:-0}" != "1" ]; then
    echo "Installing Node packages and building (needs Node 22+) ..."
    (cd "$SHOWDOWN_DIR" && npm ci --no-audit --no-fund && node build)
fi

echo
echo "Done. Start a local server with:"
echo "    node $SHOWDOWN_DIR/pokemon-showdown start --no-security --port 8000"
