# Source this file. Sets AGENTIC_MEMORY_RESOLVED_USER_ID.
#
# Resolution priority:
#   1. AGENTIC_MEMORY_USER_ID env var (explicit override)
#   2. ~/.agentic-memory/identity.json cache (pinned to current AGENTIC_MEMORY_API_KEY fingerprint)
#   3. Derived: "agentic-memory-" + sha256(AGENTIC_MEMORY_API_KEY)[:12]
#   4. Fallback: $USER, else "default"
#
# Same AGENTIC_MEMORY_API_KEY across machines yields the same user_id, which fixes
# the "47 user buckets per account" symptom from running on multiple
# laptops with different $USER values.

_agentic_memory_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | cut -d' ' -f1
  else
    shasum -a 256 | cut -d' ' -f1
  fi
}

_agentic_memory_resolve_identity() {
  if [ -n "${AGENTIC_MEMORY_USER_ID:-}" ]; then
    printf '%s' "$AGENTIC_MEMORY_USER_ID"
    return
  fi

  local api_key="${AGENTIC_MEMORY_API_KEY:-}"
  local cache="$HOME/.agentic-memory/identity.json"

  if [ -n "$api_key" ]; then
    local digest
    digest=$(printf '%s' "$api_key" | _agentic_memory_sha256)
    local fp="${digest:0:8}"

    if [ -f "$cache" ]; then
      local cached_fp cached_id
      cached_fp=$(jq -r '.api_key_fingerprint // ""' "$cache" 2>/dev/null)
      cached_id=$(jq -r '.user_id // ""' "$cache" 2>/dev/null)
      if [ "$cached_fp" = "$fp" ] && [ -n "$cached_id" ]; then
        printf '%s' "$cached_id"
        return
      fi
    fi

    local derived="agentic-memory-${digest:0:12}"
    mkdir -p "$HOME/.agentic-memory" 2>/dev/null && \
      printf '{"user_id":"%s","source":"api_key","api_key_fingerprint":"%s","resolved_at":"%s"}\n' \
        "$derived" "$fp" "$(date -u +%FT%TZ)" > "$cache" 2>/dev/null
    printf '%s' "$derived"
    return
  fi

  printf '%s' "${USER:-default}"
}

AGENTIC_MEMORY_RESOLVED_USER_ID="$(_agentic_memory_resolve_identity)"
export AGENTIC_MEMORY_RESOLVED_USER_ID
