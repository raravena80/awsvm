#!/usr/bin/env bats

setup() {
  awsvm_root=$(awsvm prefix)
  awsvm default example > /dev/null
  awsvm use example > /dev/null
}

teardown() {
  awsvm delete agent_test > /dev/null 2>&1 || true
  awsvm delete agent_copy > /dev/null 2>&1 || true
  awsvm delete agent_renamed > /dev/null 2>&1 || true
  awsvm delete agent_imported > /dev/null 2>&1 || true
  rm -f "$(awsvm prefix)/configurations/example/credentials" "$(awsvm prefix)/configurations/example/config"
  rm -f "$(awsvm prefix)/exports/example.tar.gz"
  awsvm default example > /dev/null
  awsvm use example > /dev/null
}

@test "schema command outputs valid JSON and JSONL schema" {
  run awsvm schema
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.name == "awsvm" and (.commands | length > 0)' >/dev/null

  run awsvm --output=jsonl schema
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.name == "awsvm"' >/dev/null
}

@test "inventory command outputs structured RunReport JSON and JSONL with profiles" {
  awsvm_root=$(awsvm prefix)
  cat > "$awsvm_root/configurations/example/credentials" <<EOF
[default]
aws_access_key_id = AKIAIOSFODNN7EXAMPLE
aws_secret_access_key = SECRET
aws_session_token = TOKEN123
[admin]
aws_access_key_id = AKIAADMINEXAMPLE
aws_secret_access_key = SECRET2
EOF
  cat > "$awsvm_root/configurations/example/config" <<EOF
[default]
region = us-east-1
[profile admin]
region = us-west-2
EOF

  run awsvm inventory
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .current == "example" and .default == "example"' >/dev/null
  echo "$output" | jq -e '(.results[] | select(.target == "example") | .details.profiles | length) == 2' >/dev/null
  echo "$output" | jq -e '(.results[] | select(.target == "example") | .details.profiles[] | select(.name == "admin") | .region) == "us-west-2"' >/dev/null

  run awsvm --output jsonl inventory
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true' >/dev/null

  # Also test JSON export in both env and archive modes
  run awsvm --output json --input-json '{"config":"example","profile":"default","mode":"env"}' export
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.mode == "env" and .results[0].details.has_session_token == true' >/dev/null

  run awsvm --output json --input-json '{"config":"example","mode":"archive","include_keys":true}' export
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.mode == "archive" and .results[0].details.include_keys == true' >/dev/null

  run awsvm --output json --input-json "{\"file\":\"$awsvm_root/exports/example.tar.gz\",\"config\":\"agent_imported\"}" import
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].target == "agent_imported"' >/dev/null
}

@test "--output json returns RunReport envelope across all subcommands" {
  run awsvm --output json --timeout 5 --max-output-bytes 65536 --input-json '{"command":"create","config":"agent_test","output":"json"}'
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .summary.succeeded == 1 and .results[0].target == "agent_test"' >/dev/null

  run awsvm --output=json --timeout=5 --max-output-bytes=65536 --input-json='{"config":"agent_test"}' use
  [ "$status" -eq 0 ]

  run awsvm --output json default agent_test
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.default_config == "agent_test"' >/dev/null

  run awsvm --output json use example
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.config == "example"' >/dev/null

  run awsvm --output json current
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.current == "example"' >/dev/null

  run awsvm --output json prefix
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and (.results[0].details.prefix | length > 0)' >/dev/null

  run awsvm --output json --version
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and (.results[0].details.version | length > 0)' >/dev/null

  run awsvm --output json setup
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true' >/dev/null

  run awsvm --output json --input-json '{"source":"agent_test","destination":"agent_copy"}' copy
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.destination == "agent_copy"' >/dev/null

  run awsvm --output json --input-json '{"source":"agent_copy","destination":"agent_renamed"}' rename
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.destination == "agent_renamed"' >/dev/null

  run awsvm --output json list
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and (.results | length >= 3)' >/dev/null

  run awsvm --output json --input-json '{"config":"agent_renamed"}' delete
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.deleted == true' >/dev/null
}

@test "--output json classifies validation_error and not_found" {
  run awsvm --output invalid_fmt list
  [ "$status" -eq 1 ]

  run awsvm --output json use
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "validation_error"' >/dev/null

  run awsvm --output json use nonexistent_config_xyz
  [ "$status" -eq 2 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "not_found"' >/dev/null

  run awsvm --output json create
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "validation_error"' >/dev/null

  run awsvm --output json create default
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "validation_error"' >/dev/null

  run awsvm --output json delete nonexistent_cfg
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "not_found"' >/dev/null

  run awsvm --output json copy nonexistent_cfg dst
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "not_found"' >/dev/null

  run awsvm --output json rename nonexistent_cfg dst
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "not_found"' >/dev/null

  run awsvm --output json export
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "validation_error"' >/dev/null

  run awsvm --output json export nonexistent_cfg
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "not_found"' >/dev/null

  run awsvm --output json --input-json '["not_an_object"]' list
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "validation_error"' >/dev/null
}

@test "--read-only blocks mutating commands with policy_blocked" {
  run awsvm --output json --read-only create agent_test
  [ "$status" -eq 3 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "policy_blocked"' >/dev/null
  [ ! -d "$(awsvm prefix)/configurations/agent_test" ]

  run awsvm --output json --read-only delete example
  [ "$status" -eq 3 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "policy_blocked"' >/dev/null
  [ -d "$(awsvm prefix)/configurations/example" ]
}

@test "--dry-run validates without mutating state" {
  run awsvm --output json --dry-run create agent_test
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .summary.dry_run == true' >/dev/null
  [ ! -d "$(awsvm prefix)/configurations/agent_test" ]

  run awsvm --output json --dry-run delete example
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .summary.dry_run == true' >/dev/null
  [ -d "$(awsvm prefix)/configurations/example" ]
}

@test "--max-output-bytes truncates oversized JSON responses safely" {
  run awsvm --output json --max-output-bytes 50 create agent_test
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .truncated == true and .max_output_bytes == 50' >/dev/null
}

@test "mcp server responds to initialize, ping, tools/list, tools/call, notifications, and error cases" {
  req=$'{"jsonrpc":"2.0","method":"notifications/initialized"}\n{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}\n{"jsonrpc":"2.0","id":2,"method":"ping","params":{}}\n{"jsonrpc":"2.0","id":3,"method":"tools/list","params":{}}\n{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"awsvm_current","arguments":{}}}\n{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"unknown_tool","arguments":{}}}\n{"jsonrpc":"2.0","id":6,"method":"unknown_method","params":{}}\nnot_valid_json'
  run bash -c "printf '%s\n' '$req' | awsvm mcp"
  [ "$status" -eq 0 ]
  echo "${lines[0]}" | jq -e '.id == 1 and .result.serverInfo.name == "awsvm"' >/dev/null
  echo "${lines[1]}" | jq -e '.id == 2 and .result == {}' >/dev/null
  echo "${lines[2]}" | jq -e '.id == 3 and (.result.tools | length > 0)' >/dev/null
  echo "${lines[3]}" | jq -e '.id == 4 and .result.isError == false' >/dev/null
  echo "${lines[4]}" | jq -e '.id == 5 and .error.code == -32601' >/dev/null
  echo "${lines[5]}" | jq -e '.id == 6 and .error.code == -32601' >/dev/null
  echo "${lines[6]}" | jq -e '.error.code == -32700' >/dev/null

  # Verify MCP --read-only blocks mutating tools
  ro_req='{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"awsvm_delete","arguments":{"config":"example"}}}'
  run bash -c "printf '%s\n' '$ro_req' | awsvm mcp --read-only"
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.id == 7 and .result.isError == true' >/dev/null
  echo "$output" | jq -r '.result.content[0].text' | jq -e '.ok == false and .results[0].error_category == "policy_blocked"' >/dev/null

  # Verify MCP --install registers config in HOME
  local tmp_home
  tmp_home="$(mktemp -d)"
  run env HOME="$tmp_home" awsvm mcp --install --read-only
  [ "$status" -eq 0 ]
  [ -f "$tmp_home/.claude.json" ]
  jq -e '.mcpServers.awsvm.args == ["mcp","--read-only"]' "$tmp_home/.claude.json" >/dev/null
  run env HOME="$tmp_home" awsvm --output json mcp --install
  [ "$status" -eq 0 ]
  rm -rf "$tmp_home"
}
