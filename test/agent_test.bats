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
  rm -f "$(awsvm prefix)/configurations/example/credentials" "$(awsvm prefix)/configurations/example/config"
  rm -f "$(awsvm prefix)/exports/example.tar.gz"
  awsvm default example > /dev/null
  awsvm use example > /dev/null
}

@test "schema command outputs valid JSON schema" {
  run awsvm schema
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.name == "awsvm" and (.commands | length > 0)' >/dev/null
}

@test "inventory command outputs structured RunReport JSON with profiles" {
  awsvm_root=$(awsvm prefix)
  cat > "$awsvm_root/configurations/example/credentials" <<EOF
[default]
aws_access_key_id = AKIAIOSFODNN7EXAMPLE
aws_secret_access_key = SECRET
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
}

@test "--output json returns RunReport envelope across subcommands" {
  run awsvm --output json --input-json '{"config":"agent_test"}' create
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .summary.succeeded == 1 and .results[0].target == "agent_test"' >/dev/null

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
  run awsvm --output json use nonexistent_config_xyz
  [ "$status" -eq 2 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "not_found"' >/dev/null

  run awsvm --output json create
  [ "$status" -eq 1 ]
  echo "$output" | jq -e '.ok == false and .results[0].error_category == "validation_error"' >/dev/null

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

@test "mcp server responds to initialize, ping, tools/list, tools/call, and --read-only" {
  req=$'{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}\n{"jsonrpc":"2.0","id":2,"method":"ping","params":{}}\n{"jsonrpc":"2.0","id":3,"method":"tools/list","params":{}}\n{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"awsvm_current","arguments":{}}}'
  run bash -c "printf '%s\n' '$req' | awsvm mcp"
  [ "$status" -eq 0 ]
  echo "${lines[0]}" | jq -e '.id == 1 and .result.serverInfo.name == "awsvm"' >/dev/null
  echo "${lines[1]}" | jq -e '.id == 2 and .result == {}' >/dev/null
  echo "${lines[2]}" | jq -e '.id == 3 and (.result.tools | length > 0)' >/dev/null
  echo "${lines[3]}" | jq -e '.id == 4 and .result.isError == false' >/dev/null

  # Verify MCP --read-only blocks mutating tools
  ro_req='{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"awsvm_delete","arguments":{"config":"example"}}}'
  run bash -c "printf '%s\n' '$ro_req' | awsvm mcp --read-only"
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.id == 5 and .result.isError == true' >/dev/null
  echo "$output" | jq -r '.result.content[0].text' | jq -e '.ok == false and .results[0].error_category == "policy_blocked"' >/dev/null
}
