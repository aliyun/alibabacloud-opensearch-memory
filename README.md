# Agentic Memory Extension for Claude Code, Claude Cowork, Cursor, Codex & QoderWork

Add persistent memory to your AI workflows. Store, retrieve, and manage memories across sessions using the Agentic Memory Platform. Works with **Claude Code** (CLI), **Claude Cowork** (desktop app), **Cursor**, **QoderWork**, and **Codex**.

## Step 1: Set your API key

> **You must complete this step before installing the plugin.**

1. Sign up at https://opensearch.console.aliyun.com/cn-shanghai/rag/server-market if you haven't already
2. Go to api-keys
3. Click **Create API Key**, copy the key (starts with `OS-`) and baseurl (http://xxx.platform-cn-shanghai.opensearch.aliyuncs.com)
4. Add it to your shell profile:

   ```bash
   # For zsh (default on macOS)
   echo 'export AGENTIC_MEMORY_API_KEY="OS-your-api-key"' >> ~/.zshrc
   echo 'export AGENTIC_MEMORY_BASE_URL="http://xxx.platform-cn-shanghai.opensearch.aliyuncs.com"' >> ~/.zshrc
   source ~/.zshrc

   # For bash
   echo 'export AGENTIC_MEMORY_API_KEY="OS-your-api-key"' >> ~/.bashrc
   echo 'export AGENTIC_MEMORY_BASE_URL="http://xxx.platform-cn-shanghai.opensearch.aliyuncs.com"' >> ~/.bashrc
   source ~/.bashrc
   ```

5. Confirm it's set:

   ```bash
   echo $AGENTIC_MEMORY_API_KEY
   echo $AGENTIC_MEMORY_BASE_URL
   ```

## Step 2: Install the plugin

Choose one of the options below. All require `AGENTIC_MEMORY_API_KEY` to be set first (see above).

### Claude Code (CLI) / Claude Cowork (Desktop)

Claude Code and Claude Cowork share the same plugin system.

**CLI:**

```
claude plugin marketplace add aliyun/alibabacloud-opensearch-memory
claude plugin install agentic-memory@agentic-memory-plugins
```

**Cowork desktop app:** Open the Cowork tab, click **Customize** in the sidebar, click **Browse plugins**, and install Agentic Memory.

This installs the full plugin including the MCP server, lifecycle hooks (automatic memory capture).

### QoderWork

1. Git clone this repo and zip the directory:
```
git clone https://github.com/aliyun/alibabacloud-opensearch-memory.git && zip -r alibabacloud-opensearch-memory.zip alibabacloud-opensearch-memory
```
2. Then, in QoderWork, import `alibabacloud-opensearch-memory.zip` via Expert Kits -> Install Kit in the top-right corner
3. Since QoderWork doesn't support env vars in `url`, you should manually replace `${AGENTIC_MEMORY_BASE_URL}` and `${AGENTIC_MEMORY_API_KEY}` in `~/.qoderwork/plugins-custom/agentic-memory/.mcp.json` with real values.
4. Since QoderWork doesn't support hooks subdirs, you should manually add settings from `~/.qoderwork/plugins-custom/agentic-memory/hooks/hooks.json` to `~/.qoderwork/settings.json`. Remember to replace ${CLAUDE_PLUGIN_ROOT} with real prefix `~/.qoderwork/plugins-custom/agentic-memory`.
5. Add execute permissions to all scripts: `chmod +x ~/.qoderwork/plugins-custom/agentic-memory/scripts/*` 
6. Finally, restart QoderWork.


### Codex

**Option A — Direct MCP** (fastest, MCP only):

Codex reads MCP servers from `~/.codex/config.toml` as TOML. Add:

```toml
[mcp_servers.agentic-memory]
url = "${AGENTIC_MEMORY_BASE_URL}/v1/agentic-memory/mcp"
bearer_token_env_var = "AGENTIC_MEMORY_API_KEY"
```

Export `AGENTIC_MEMORY_API_KEY` and `AGENTIC_MEMORY_BASE_URL` in your shell and restart Codex. If your Codex version doesn't interpolate env vars inside `url`, replace `${AGENTIC_MEMORY_BASE_URL}` with the literal base URL from Step 1. `codex mcp add` only supports stdio servers, so HTTP servers like Agentic Memory's must be added via `config.toml` directly (or via the **Plugins → Connect to a custom MCP → Streamable HTTP** UI in the Codex app).

**Option B — Sideload the plugin** (full experience: MCP + skills + opt-in hooks):

Clone the repo and register the bundled marketplace with one CLI call:

```bash
git clone https://github.com/aliyun/alibabacloud-opensearch-memory.git ~/codex-plugins/agentic-memory-source
codex plugin marketplace add ~/codex-plugins/agentic-memory-source
```

This points Codex at the repo's `.agents/plugins/marketplace.json`, which references `agentic-memory-plugin/` as the local source. Restart Codex, run `/plugins`, and install **Agentic Memory** from the **Agentic Memory Plugins** marketplace.

> **Don't combine with Option A.** The plugin manifest auto-registers `agentic-memory` as an MCP server via `agentic-memory-plugin/.codex-mcp.json` — adding a manual `[mcp_servers.agentic-memory]` block would duplicate the registration.

**Optional — enable lifecycle hooks.** Codex doesn't auto-wire hooks from plugin manifests; it only reads `~/.codex/hooks.json` (or `<repo>/.codex/hooks.json`) ([docs](https://developers.openai.com/codex/hooks)). Run the bundled installer once to merge Agentic Memory's entries:

```bash
python3 ~/codex-plugins/agentic-memory-source/agentic-memory-plugin/scripts/install_codex_hooks.py
```

This merges three entries into `~/.codex/hooks.json` with absolute paths pointing into your clone:

| Event | What it does |
|-------|--------------|
| `SessionStart` | Loads prior memories as bootstrap context |
| `UserPromptSubmit` | Injects relevant memories into the prompt |
| `Stop` | Reminds the agent to persist learnings at turn end |

Re-running the installer is idempotent (replaces the Agentic Memory entries rather than duplicating) and preserves any other hooks you have. To remove: `python3 .../install_codex_hooks.py --uninstall`. If you move or delete the clone directory, re-run the installer from the new location — the hooks file stores absolute paths.

Codex hooks also require the `codex_hooks` feature flag in `~/.codex/config.toml`:

```toml
[features]
codex_hooks = true
```

The installer prints a reminder if the flag isn't set. Restart Codex after editing the config.

**Managing the plugin:**

```bash
codex plugin marketplace upgrade               # pull latest plugin versions
codex plugin marketplace remove agentic-memory-plugins   # unregister the marketplace
```

### Cursor

> **Already have `agentic-memory` configured as an MCP server?** Remove the existing entry from your Cursor MCP settings before installing to avoid duplicate tools.

**Manual configuration** (MCP server only):

Add the following to your `.cursor/mcp.json`:

```json
{
  "mcpServers": {
    "agentic-memory": {
      "url": "${env:AGENTIC_MEMORY_BASE_URL}/v1/agentic-memory/mcp",
      "headers": {
        "Authorization": "Bearer ${env:AGENTIC_MEMORY_API_KEY}"
      }
    }
  }
}
```

## Verify it works

After installing, confirm the MCP server is connected:

1. Start a new session (or restart your current one)
2. Ask: *"Search my memories for hello"*
3. If the `agentic-memory` tools appear and respond, you're all set

## What's included

| Component | Claude Code / Cowork | QoderWork | Cursor (Manual) | Codex (Sideload) | Codex (Direct MCP) |
|-----------|:--------------------:|:---------:|:------------------------:|:----------------:|:------------------:|
| MCP Server | Yes | Yes | Yes | Yes | Yes |
| Lifecycle Hooks | Yes | Yes | No | Opt-in | No |
| Memory Protocol Skill | No | Yes | No | Yes | No |

- **MCP Server** — Connects to the Agentic Memory remote MCP server at `${AGENTIC_MEMORY_BASE_URL}/v1/agentic-memory/mcp`, providing tools to add, search, update, and delete memories. No local dependencies required.
- **Lifecycle Hooks** — Automatic memory capture at key points. Claude Code and Cursor wire hooks up natively when the plugin is installed (session start, context compaction, task completion, session end). Codex hooks are opt-in via a one-time installer (`scripts/install_codex_hooks.py`) that writes entries into `~/.codex/hooks.json` for `SessionStart`, `UserPromptSubmit`, and `Stop`.
- **Memory Protocol Skill** — Codex-specific skill that instructs the agent to retrieve relevant memories at task start, store learnings on completion, and capture session state before context loss. Complements the lifecycle hooks on Codex.

## Updating the plugin

When the plugin updates (new version pulled from the marketplace, or a fresh local install), the MCP server connection in your existing Claude Code / Cursor / Codex session is left holding a stale handle and stops responding. **Restart your client to reconnect:**

- **Claude Code:** run `/restart` in the prompt, or close and reopen the CLI.
- **Cursor:** quit and relaunch.
- **Codex:** restart the editor session.

Your `AGENTIC_MEMORY_API_KEY` doesn't need to be re-entered — the auth header is re-read from your environment on the new session. The plugin's MCP config uses `${AGENTIC_MEMORY_API_KEY}` interpolation at session start, not at install time, so as long as the env var is set persistently (in your shell profile or `~/.claude/settings.json` `env` block), reconnection is automatic on restart.

If reconnection still fails after a restart, check that `AGENTIC_MEMORY_API_KEY` is reachable in the new shell (`echo $AGENTIC_MEMORY_API_KEY`) and confirm you're using a key that starts with `OS-`.

## MCP Tools

Once installed, the following tools are available:

| Tool | Description |
|------|-------------|
| `add_memory` | Save text or conversation history for a user/agent |
| `search_memories` | Semantic search across memories with filters |
| `get_memory` | Retrieve a specific memory by ID |
| `update_memory` | Overwrite a memory's text by ID |
| `delete_memory` | Delete a single memory by ID |

## Acknowledgments

This project is derived from [mem0ai/mem0](https://github.com/mem0ai/mem0) (specifically the `mem0-plugin` directory and skills), licensed under
the Apache License 2.0.