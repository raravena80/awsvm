# AwsVM [![CI](https://github.com/raravena80/awsvm/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/raravena80/awsvm/actions/workflows/ci.yml) [![Release](https://img.shields.io/github/v/tag/raravena80/awsvm?label=release)](https://github.com/raravena80/awsvm/tags) [![Coverage](https://img.shields.io/badge/coverage-80%25-brightgreen)](https://github.com/raravena80/awsvm/actions/workflows/ci.yml) [![ShellCheck](https://img.shields.io/badge/ShellCheck-passing-brightgreen)](https://github.com/raravena80/awsvm/actions/workflows/ci.yml) [![MCP](https://img.shields.io/badge/MCP-stdio-blueviolet)](https://modelcontextprotocol.io) [![Apache Licensed](https://img.shields.io/badge/license-Apache2.0-blue.svg)](https://raw.githubusercontent.com/raravena80/awsvm/main/LICENSE)

Simple AWS environment manager, inspired by [rvm](https://rvm.io/), with agent-first CLI structured output and a built-in MCP server.

`awsvm` helps you manage multiple AWS configurations and switch between them easily. The command-line output is colorized in interactive terminals and supports machine-parseable JSON/JSONL envelopes for AI agents and automation.

## Installation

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
   Follow the instructions on the screen to add `awsvm` to your shell's startup file (e.g., `~/.bash_profile` or `~/.zshrc`).

4. **Reload your shell:**
   Open a new terminal window or source your profile file (e.g., `source ~/.bash_profile`).

5. **(Optional) Import your old configuration:**
   ```bash
   awsvm create old_config
   mv ~/.aws.bak/* ~/.awsvm/configurations/old_config/
   rm -rf ~/.aws.bak
   ```

## Usage

`awsvm` works by maintaining a set of configurations in the `~/.awsvm/configurations` directory. Each configuration is a directory containing your AWS config files.

### `awsvm use {config_name}`
Switch to a different AWS configuration. This command works by creating a symlink from `~/.aws` to the selected configuration directory (`~/.awsvm/configurations/{config_name}`).

**Shortcut:** You can also just type `awsvm {config_name}`.

### `awsvm export {config_name} [profile] [--archive|--env] [--include-keys]`
Export AWS credentials as environment variables, or archive a configuration directory to `exports/{config_name}.tar.gz`.

To export environment variables into your current shell session:
```bash
eval $(awsvm export my_config)
```
This sets `AWS_PROFILE`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` (if available), and `AWS_DEFAULT_REGION`.

To create a tar.gz archive of a configuration (excluding `.pem` keys unless `--include-keys` is passed):
```bash
awsvm export my_config --archive
# or
awsvm archive my_config --include-keys
```

### `awsvm import {archive_file} {config_name}`
Import an archived configuration `.tar.gz` file into a new configuration directory.

### `awsvm list`
List all available configurations. The current and default configurations are marked.

### `awsvm inventory`
Output a structured JSON inventory of all configurations, their active/default status, and discovered profiles/regions (without exposing secret keys).

### `awsvm create {config_name}`
Create a new, empty configuration directory and switch to it.

### `awsvm delete {config_name}`
Delete a configuration.

### `awsvm copy {source} {destination}`
Copy an existing configuration to a new one.

### `awsvm rename {old_name} {new_name}`
Rename a configuration (preserving `current` and `default` symlinks if they point to `old_name`).

### `awsvm default [config_name]`
Set the default configuration, or switch to the default configuration when called with no arguments.

### `awsvm edit {config_name}`
Open a configuration directory in your default editor (`$EDITOR`).

### `awsvm current`
Display the name of the current configuration.

### `awsvm update`
Update `awsvm` to the latest version from the git repository.

## Agent-First CLI & MCP Server

`awsvm` includes first-class support for AI agents (Claude Code, Antigravity, Codex):

- **Structured Output (`--output json|jsonl` / `-o json`)**: Returns a standard `RunReport` envelope (`ok`, `summary`, `results`, `error_category`).
- **Structured Input (`--input-json '{...}'`)**: Pass parameters as a JSON object without shell quoting hazards.
- **Safety Guardrails (`--dry-run`, `--read-only`, `--max-output-bytes`)**: Preview operations safely or block mutating commands with `error_category: "policy_blocked"`.
- **Self-Discovery (`awsvm schema`, `awsvm inventory`)**: Inspect CLI contracts, JSON schemas, and configured profiles.
- **MCP Server (`awsvm mcp [--read-only]`)**: Built-in JSON-RPC 2.0 Model Context Protocol server over `stdio`.
- **Bundled Skill ([SKILL.md](file:///Users/raravena/git/awsvm/SKILL.md))**: Ready-to-use agent skill definition.

## Configuration

Each configuration is a directory inside `~/.awsvm/configurations/`. When you switch to a configuration with `awsvm use`, this directory is symlinked to `~/.aws`.

A typical configuration directory can contain:
* `credentials`: A file in INI format containing your AWS access keys.
  ```ini
  [default]
  aws_access_key_id = YOUR_ACCESS_KEY
  aws_secret_access_key = YOUR_SECRET_KEY
  ```
* `config`: A file in INI format for other settings, like the default region.
  ```ini
  [default]
  region = us-east-1
  ```
* Other files, like PEM keys for EC2 instances.

## Handy Prompt Function

You can use `awsvm current` in your `PS1` to see your current config in your prompt:
```bash
PS1="\$(awsvm current) $ "
```

## Running Tests

Run the BATS test suite locally:
```bash
./test/test.sh
```
