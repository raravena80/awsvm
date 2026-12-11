# AwsVM [![CI](https://github.com/raravena80/awsvm/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/raravena80/awsvm/actions/workflows/ci.yml) [![Release](https://img.shields.io/github/v/tag/raravena80/awsvm?label=release)](https://github.com/raravena80/awsvm/tags) [![Coverage](https://img.shields.io/badge/coverage-80%25-brightgreen)](https://github.com/raravena80/awsvm/actions/workflows/ci.yml) [![ShellCheck](https://img.shields.io/badge/ShellCheck-passing-brightgreen)](https://github.com/raravena80/awsvm/actions/workflows/ci.yml) [![MCP](https://img.shields.io/badge/MCP-stdio-blueviolet)](https://modelcontextprotocol.io) [![Apache Licensed](https://img.shields.io/badge/license-Apache2.0-blue.svg)](https://raw.githubusercontent.com/raravena80/awsvm/main/LICENSE)

`awsvm` is an **agent-friendly AWS configuration and environment manager**, inspired by [rvm](https://rvm.io/), with structured JSON/JSONL output, safety guardrails (`--read-only`, `--dry-run`), configuration archiving, and a built-in **Model Context Protocol (MCP)** server.

<p align="center">
  <img src="assets/demo.svg" alt="awsvm animated terminal demo" width="860">
</p>

## Features

- **Multiple AWS Environments (`~/.awsvm/configurations`)**: Switch `~/.aws` symlinks or export profile credentials across multiple AWS accounts and configurations.
- **Per-Directory `.awsvm` Overrides (`awsvm local`) & Status (`awsvm status`)**: Pin a project directory to a specific AWS configuration via `.awsvm` and inspect active/default/local configurations and profile health at a glance.
- **Structured Agent Output (`--output json | jsonl`)**: Emits a deterministic `RunReport` envelope (`ok`, `summary`, `results`, and actionable `error_category` enums: `validation_error`, `policy_blocked`, `not_found`).
- **Built-in MCP Server (`awsvm mcp`)**: Native JSON-RPC 2.0 MCP server over `stdio` exposing configuration discovery, switching, export, and lifecycle tools.
- **Agent Safety Guardrails**:
  - `--read-only`: Blocks mutating operations (`create`, `delete`, `copy`, `rename`, `use`, `default`, `local`, `import`, `archive`, `update`) with `error_category: "policy_blocked"`.
  - `--dry-run`: Validates parameters and target configurations without modifying directories or symlinks.
  - `--max-output-bytes`: Caps output size and sets `truncated: true` if exceeded.
  - `--input-json`: Accepts a structured JSON object payload overriding CLI positional arguments.

## Architecture

```mermaid
flowchart LR
    Actor["Human Operator / AI Agent"] --> Entry["awsvm CLI or MCP Server (stdio)"]
    Entry --> Guard["Safety Guardrails (--read-only / --dry-run)"]
    Guard --> Store["~/.awsvm/configurations/<env>"]
    Store --> Symlink["~/.aws Symlink (awsvm use / local)"]
    Store --> EnvVars["Shell Env Vars (awsvm export --env)"]
    Store --> Archive["Tarball Backup (awsvm archive / import)"]
```

## Installation

### Via Homebrew (macOS & Linux)

```bash
brew install raravena80/tap/awsvm
```

### Manual Installation

1. **Backup your existing AWS configuration (if any):**
   ```bash
   mv ~/.aws ~/.aws.bak
   ```

2. **Clone the repository:**
   ```bash
   git clone https://github.com/raravena80/awsvm.git ~/.awsvm
   ```

3. **Initialize `awsvm`:**
   ```bash
   ~/.awsvm/bin/awsvm init
   ```
   Add the printed `eval "$(~/.awsvm/bin/awsvm init -)"` line to your shell profile (`~/.bash_profile`, `~/.zshenv`, or `~/.config/fish/config.fish`) and reload your shell.

4. **(Optional) Import your previous configuration:**
   ```bash
   awsvm create old_config
   mv ~/.aws.bak/* ~/.awsvm/configurations/old_config/
   rm -rf ~/.aws.bak
   ```

## Usage

```text
Usage:
  awsvm [global-flags] <command> [<args>]
  awsvm <config_name>

Available Commands:
  use <config>                         Switch to the specified AWS configuration
  local [config|--unset]               Pin, show, or apply directory-local .awsvm configuration
  status                               Show active, default, and local .awsvm config + profiles
  list                                 List all available awsvm configurations
  inventory                            Output structured JSON inventory of all configurations and profiles
  current                              Show the currently active configuration
  default [config]                     Switch to your default configuration, or set it
  create <config>                      Create a new configuration and switch to it
  copy <src> <dst>                     Clone an existing configuration to a new name
  rename <src> <dst>                   Rename an existing configuration
  delete <config>                      Delete a configuration from awsvm
  edit <config>                        Open a configuration directory in $EDITOR
  export <config> [profile] [flags]    Export AWS credentials as env vars (--env) or tar.gz (--archive)
  archive <config> [--include-keys]    Archive a configuration to exports/<config>.tar.gz
  import <file.tar.gz> <config>        Import an archived configuration into a new configuration
  schema                               Output JSON Schema for CLI flags, input/output contracts, and MCP tools
  mcp [--read-only]                    Start JSON-RPC 2.0 Model Context Protocol (MCP) server over stdio
  prefix                               Display the root install directory of awsvm
  update                               Update awsvm to the latest version using git
  version                              Show the current version of awsvm

Global Flags:
  -o, --output <text|json|jsonl>       Output format (default "text")
      --input-json <json>              Structured JSON object overriding command arguments
      --dry-run                        Validate parameters and targets without mutating state
      --read-only                      Block mutating operations with error_category "policy_blocked"
      --timeout <seconds>              Execution timeout in seconds
      --max-output-bytes <bytes>       Maximum output size in bytes before truncation
  -h, --help                           Show help for awsvm or a subcommand
  -v, --version                        Show version information
```

## Examples

Switch to an AWS configuration (or use the shorthand `awsvm <config>`):
```bash
$ awsvm use staging
# or
$ awsvm staging
```

Export AWS credentials as environment variables (`AWS_PROFILE`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`, `AWS_DEFAULT_REGION`) into your current shell:
```bash
$ eval "$(awsvm export staging admin)"
```

Archive and import a configuration (excluding `.pem` keys by default unless `--include-keys` is passed):
```bash
$ awsvm archive staging
$ awsvm import ~/.awsvm/exports/staging.tar.gz staging-copy
```

Inspect all configurations and profiles as structured JSON:
```bash
$ awsvm inventory
```

Run a command in agent JSON mode with `--input-json` and `--dry-run`:
```bash
$ awsvm --output json --dry-run --input-json '{"config":"production"}' create
```

Start the MCP server over `stdio` (in read-only mode):
```bash
$ awsvm mcp --read-only
```

## Configuration (`~/.awsvm/configurations/<name>`)

Each configuration is a directory inside `~/.awsvm/configurations/`. When you switch to a configuration with `awsvm use`, this directory is symlinked to `~/.aws`.

- `credentials`: INI file containing AWS credentials:
  ```ini
  [default]
  aws_access_key_id = YOUR_ACCESS_KEY
  aws_secret_access_key = YOUR_SECRET_KEY
  ```
- `config`: INI file containing region and profile settings:
  ```ini
  [default]
  region = us-east-1

  [profile admin]
  region = us-west-2
  ```

## Handy Prompt Function

Include `awsvm current` in your `PS1` to display your active AWS configuration in your shell prompt:
```bash
PS1="\$(awsvm current) $ "
```

## AI Agent Integration

Auto-register `awsvm` in Claude Code (`~/.claude.json`), Cursor (`~/.cursor/mcp.json`), and Antigravity with a single command:
```bash
$ awsvm mcp --install --read-only
```

See [SKILL.md](SKILL.md) for instructions on using `awsvm` from Claude Code, Antigravity, Codex, or any MCP-compatible client.

## Part of the Agent-Native Infrastructure Toolkit

| Tool | Description | Install |
| :--- | :--- | :--- |
| **[`awsvm`](https://github.com/raravena80/awsvm)** | AWS configuration & environment manager with `.awsvm` local overrides, safety guardrails, and MCP server | `brew install raravena80/tap/awsvm` |
| **[`sshrunner`](https://github.com/raravena80/sshrunner)** | Parallel SSH command, script, and file runner with fleet drift diffing (`--diff`), ProxyJump bastion support, canary rollouts, and MCP server | `brew install raravena80/tap/sshrunner` |
| **[`ya`](https://github.com/raravena80/ya)** | Parallel SSH command runner and recursive SCP file/directory copier (`ya scp -r`) with glob filtering, drift diffing, and MCP server | `brew install raravena80/tap/ya` |
| **[`gotestsshd`](https://github.com/raravena80/gotestsshd)** | Lightweight embeddable SSH and SCP server in Go with fault injection for integration testing | `go get github.com/raravena80/gotestsshd` |

## Running Tests

```bash
./test/test.sh
```
