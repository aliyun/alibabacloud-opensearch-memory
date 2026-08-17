#!/usr/bin/env bash
# Hook: SessionStart (matcher: startup|resume|compact)
#
# Bootstraps agentic memory context at the start of every session.
# Output becomes part of Claude's context so it calls agentic memory MCP tools.
#
# Input:  JSON on stdin with session_id, source, transcript_path, model, cwd
# Output: Text injected into Claude's context (exit 0)

# Intentionally omit -e so the script always outputs a bootstrap prompt
# even if jq is missing or stdin is malformed.
set -uo pipefail

if [ -n "${AGENTIC_MEMORY_DEBUG:-}" ]; then
  mkdir -p "$HOME/.agentic-memory" && exec 2>>"$HOME/.agentic-memory/hooks.log"
fi

# Skip the bootstrap entirely if no API key is configured -- the agent
# would otherwise be told to call agentic memory MCP tools that will all fail.
if [ -z "${AGENTIC_MEMORY_API_KEY:-}" ]; then
  exit 0
fi

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=_identity.sh
. "$SCRIPT_DIR/_identity.sh"

INPUT=$(cat)
SOURCE=$(echo "$INPUT" | jq -r '.source // "startup"' 2>/dev/null || echo "startup")

# Identity line is emitted before every bootstrap variant so the agent
# uses the same user_id the hooks resolved. Without this, the agent's
# memory_search/memory_add MCP calls may bind to a different bucket
# than what the hooks write to.
echo "## Agentic Memory Identity"
echo ""
echo "Active user_id: \`$AGENTIC_MEMORY_RESOLVED_USER_ID\`"
echo ""
echo "Always include \`{\"user_id\": \"$AGENTIC_MEMORY_RESOLVED_USER_ID\"}\` (wrapped in an \`AND\` clause) in every \`memory_search\` filter and as \`user_id\` on every \`memory_add\` call. For \`memory_get_all\`, use the flat filter \`{\"user_id\": \"$AGENTIC_MEMORY_RESOLVED_USER_ID\"}\` instead. This keeps memories under one bucket regardless of which machine you're on."
echo ""

if [ "$SOURCE" = "startup" ]; then
  cat <<'EOF'
## Agentic Memory Session Bootstrap

You have access to persistent memory via the agentic memory MCP tools. Before doing anything else:

1. Call `memory_search` with a query related to the current project or user request to load relevant context.
2. Review the returned memories to understand what has been learned in prior sessions.
3. If appropriate, call `memory_get_all` to browse stored memories for this user. Its `filters` argument is flat (`{"user_id":"..."}`), unlike `memory_search`.

IMPORTANT: Do NOT skip this step. Always bootstrap context first.
EOF

elif [ "$SOURCE" = "resume" ]; then
  cat <<'EOF'
## Agentic Memory Session Resumed

This is a resumed session. Your prior context is already loaded. Before continuing:

1. Call `memory_search` with a query related to the current task to refresh relevant memories.
2. If significant time has passed, search for recent project-wide updates.

Continue where you left off.
EOF

elif [ "$SOURCE" = "compact" ]; then
  # Capture the just-generated compact summary in the background.
  # PreCompact fires too early to see this entry; SessionStart-compact
  # is the first place isCompactSummary=true is in the transcript.
  echo "$INPUT" | python3 "$SCRIPT_DIR/capture_compact_summary.py" 2>/dev/null &

  cat <<'EOF'
## Agentic Memory Post-Compaction Recovery

Context was just compacted. The Claude Code-generated compact summary
is being captured to agentic memory in the background as `metadata.type=compact_summary`.

1. Call `memory_search` to reload context, layering up to three angles:
   - `metadata.type=session_state` -- the rich pre-compaction summary you wrote
   - `metadata.type=compact_summary` -- the platform-generated condensed summary just now
   - `metadata.type=decision` / `anti_pattern` -- specific facts you stored during the session
2. Continue working from the recovered context.
EOF
fi

exit 0
