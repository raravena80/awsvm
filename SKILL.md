---
name: awsvm
description: Manage and switch AWS configurations, profiles, environment variables, and archives via CLI or MCP server.
---

# awsvm Skill Guide

`awsvm` is an AWS configuration and environment manager with agent-first CLI modes, structured JSON output, safety guardrails (`--dry-run`, `--read-only`), and a built-in Model Context Protocol (`awsvm mcp`) server.

## Quick Self-Discovery

1. **Inspect CLI & Output Schema**:
   ```bash
   awsvm schema
   ```
2. **Inspect Configured AWS Environments & Profiles**:
   ```bash
   awsvm inventory
   ```

## Agent-First CLI Usage

Always pass `--output json` (or `-o json` / `-o jsonl`) when invoking `awsvm` programmatically so stdout emits a deterministic `RunReport` JSON envelope and human notices go to `stderr`.

### Structured Input (`--input-json`)

Avoid shell quoting issues by passing parameters via `--input-json`:

```bash
# Switch to an AWS configuration
awsvm --output json --input-json '{"config":"staging"}' use

# Create a new configuration (dry-run validation)
awsvm --output json --dry-run --input-json '{"config":"production"}' create

# Copy a configuration
awsvm --output json --input-json '{"source":"staging","destination":"staging-backup"}' copy

# Export environment variables for a specific profile
awsvm --output json --input-json '{"config":"staging","profile":"admin","mode":"env"}' export

# Archive a configuration to exports/<config>.tar.gz
awsvm --output json --input-json '{"config":"staging","mode":"archive","include_keys":false}' export
```

### Safety Guardrails

- `--read-only`: Blocks any mutating subcommand (`create`, `delete`, `copy`, `rename`, `use`, `default`, `import`, `export --archive`, `update`) with `error_category: "policy_blocked"` and exit code `3`.
- `--dry-run`: Validates target existence and arguments without modifying directories or symlinks (`summary.dry_run: true`).
- `--max-output-bytes <N>`: Caps output size and sets `truncated: true` if exceeded.

### Output Envelope & Error Categories

All `--output json` commands return:

```json
{
  "ok": true,
  "summary": {
    "total": 1,
    "succeeded": 1,
    "failed": 0,
    "skipped": 0,
    "duration_ms": 0,
    "dry_run": false,
    "read_only": false
  },
  "results": [
    {
      "target": "staging",
      "status": "succeeded",
      "stdout": "Using aws config \"staging\"",
      "details": {
        "config": "staging"
      },
      "duration_ms": 0
    }
  ]
}
```

When `ok` is `false`, inspect `results[0].error_category`:
- `validation_error`: Fix missing or invalid CLI arguments / JSON payload.
- `policy_blocked`: Operation blocked by `--read-only` mode.
- `not_found`: Target configuration or archive file does not exist.

## Built-in MCP Server (`awsvm mcp`)

Register `awsvm` as an MCP server over `stdio`:

```json
{
  "mcpServers": {
    "awsvm": {
      "command": "awsvm",
      "args": ["mcp"]
    }
  }
}
```

Pass `["mcp", "--read-only"]` to restrict the MCP server to non-destructive inspection tools (`awsvm_inventory`, `awsvm_current`, `awsvm_export` in env mode).
