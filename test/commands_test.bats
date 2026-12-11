#!/usr/bin/env bats

setup() {
  awsvm default example > /dev/null
  awsvm use example > /dev/null
}

teardown() {
  awsvm delete cmd_test > /dev/null 2>&1 || true
  awsvm delete cmd_renamed > /dev/null 2>&1 || true
  rm -f "$(awsvm prefix)/exports/example.tar.gz"
  awsvm default example > /dev/null
  awsvm use example > /dev/null
}

@test "create and delete configuration" {
  run awsvm create cmd_test
  [ "$status" -eq 0 ]
  [ -d "$(awsvm prefix)/configurations/cmd_test" ]

  run awsvm current
  [ "$status" -eq 0 ]
  [ "$output" = "cmd_test" ]

  run awsvm use example
  [ "$status" -eq 0 ]

  run awsvm delete cmd_test
  [ "$status" -eq 0 ]
  [ ! -d "$(awsvm prefix)/configurations/cmd_test" ]
}

@test "rename configuration updates active and default symlinks" {
  awsvm create cmd_test > /dev/null
  awsvm default cmd_test > /dev/null
  awsvm use cmd_test > /dev/null

  run awsvm rename cmd_test cmd_renamed
  [ "$status" -eq 0 ]
  [ ! -d "$(awsvm prefix)/configurations/cmd_test" ]
  [ -d "$(awsvm prefix)/configurations/cmd_renamed" ]

  run awsvm current
  [ "$status" -eq 0 ]
  [ "$output" = "cmd_renamed" ]

  run awsvm default
  [ "$status" -eq 0 ]
  [[ "$output" == *'Using aws config "cmd_renamed"'* ]]
}

@test "shorthand awsvm <config_name> switches active config and invalid command fails" {
  awsvm create cmd_test > /dev/null
  awsvm use example > /dev/null

  run awsvm cmd_test
  [ "$status" -eq 0 ]
  [[ "$output" == *'Using aws config "cmd_test"'* ]]

  run awsvm current
  [ "$output" = "cmd_test" ]

  run awsvm unknown_subcommand_xyz
  [ "$status" -eq 1 ]
}

@test "edit command validates arguments, EDITOR, and JSON output" {
  run awsvm edit
  [ "$status" -eq 1 ]

  run env EDITOR="" awsvm edit example
  [ "$status" -ne 0 ]

  run env EDITOR="true" awsvm edit nonexistent_cfg
  [ "$status" -eq 1 ]

  run env EDITOR="true" awsvm edit example
  [ "$status" -eq 0 ]

  run env EDITOR="true" awsvm --output json edit example
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].target == "example"' >/dev/null
}

@test "help, commands, completions, archive, update, and init subcommands" {
  run awsvm --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: awsvm <command>"* ]]

  run awsvm help export
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: awsvm export"* ]]

  run awsvm help nonexistent_cmd
  [ "$status" -eq 0 ]
  [[ "$output" == *"no such command"* ]]

  run awsvm help --complete
  [ "$status" -eq 0 ]

  run awsvm commands
  [ "$status" -eq 0 ]
  [[ "$output" == *"inventory"* ]]

  run awsvm commands --sh
  [ "$status" -eq 0 ]
  [[ "$output" == *"shell"* ]]

  run awsvm commands --no-sh
  [ "$status" -eq 0 ]
  [[ "$output" == *"list"* ]]

  run awsvm commands --complete
  [ "$status" -eq 0 ]

  run awsvm completions
  [ "$status" -eq 1 ]

  run awsvm completions use
  [ "$status" -eq 0 ]
  [[ "$output" == *"example"* ]]

  run awsvm sh-shell example
  [ "$status" -eq 0 ]
  [ "$output" = "example" ]

  run awsvm archive example
  [ "$status" -eq 0 ]
  [ -f "$(awsvm prefix)/exports/example.tar.gz" ]

  run awsvm export example --archive
  [ "$status" -eq 0 ]

  run awsvm --dry-run update
  [ "$status" -eq 0 ]

  run awsvm --output json --dry-run update
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .summary.skipped == 1' >/dev/null

  run awsvm init bash
  [ "$status" -eq 1 ]

  run awsvm init zsh
  [ "$status" -eq 1 ]

  run awsvm init fish
  [ "$status" -eq 1 ]

  run awsvm init - zsh
  [ "$status" -eq 0 ]

  run awsvm init - fish
  [ "$status" -eq 0 ]

  run awsvm init
  [ "$status" -eq 1 ]

  run awsvm init tcsh
  [ "$status" -eq 1 ]

  run awsvm copy --complete
  [ "$status" -eq 0 ]

  run awsvm rename --complete
  [ "$status" -eq 0 ]

  run awsvm delete --complete
  [ "$status" -eq 0 ]

  run awsvm default --complete
  [ "$status" -eq 0 ]

  run awsvm edit --complete
  [ "$status" -eq 0 ]

  run awsvm export --complete
  [ "$status" -eq 0 ]

  run "$(awsvm prefix)/libexec/awsvm" version
  [ "$status" -eq 0 ]

  run awsvm status
  [ "$status" -eq 0 ]
  [[ "$output" == *"Active Config:"* ]]

  run awsvm --output json status
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.current == "example"' >/dev/null

  run awsvm local --complete
  [ "$status" -eq 0 ]

  local tmp_proj
  tmp_proj="$(mktemp -d)"
  pushd "$tmp_proj" > /dev/null
  awsvm create cmd_test > /dev/null
  cat > "$(awsvm prefix)/configurations/cmd_test/credentials" <<EOF
[default]
aws_access_key_id = AKIATEST
aws_secret_access_key = SECRETTEST
aws_session_token = TOKENTEST
EOF
  cat > "$(awsvm prefix)/configurations/cmd_test/config" <<EOF
[default]
region = us-east-1
EOF
  awsvm use example > /dev/null

  run awsvm local
  [ "$status" -eq 1 ]

  run awsvm local nonexistent_cfg
  [ "$status" -eq 2 ]

  run awsvm --output json local cmd_test
  [ "$status" -eq 0 ]
  [ -f ".awsvm" ]
  [ "$(awsvm current)" = "cmd_test" ]

  run awsvm status
  [ "$status" -eq 0 ]
  [[ "$output" == *"Local (.awsvm):"* ]]

  run awsvm --output json status
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and (.results[0].details.profiles | length == 1)' >/dev/null

  awsvm use example > /dev/null
  run awsvm local
  [ "$status" -eq 0 ]
  [ "$output" = "cmd_test" ]
  [ "$(awsvm current)" = "cmd_test" ]

  run awsvm --output json local
  [ "$status" -eq 0 ]
  echo "$output" | jq -e '.ok == true and .results[0].details.config == "cmd_test"' >/dev/null

  run awsvm --output json local --unset
  [ "$status" -eq 0 ]
  [ ! -f ".awsvm" ]

  run awsvm local cmd_test
  [ "$status" -eq 0 ]
  run awsvm local --unset
  [ "$status" -eq 0 ]
  [ ! -f ".awsvm" ]

  popd > /dev/null
  rm -rf "$tmp_proj"
}

@test "error validation on copy, rename, default, and import" {
  run awsvm copy
  [ "$status" -eq 1 ]

  run awsvm copy nonexistent_src dst
  [ "$status" -eq 1 ]

  run awsvm copy example
  [ "$status" -eq 1 ]

  run awsvm rename
  [ "$status" -eq 1 ]

  run awsvm rename nonexistent_src dst
  [ "$status" -eq 1 ]

  run awsvm rename example
  [ "$status" -eq 1 ]

  run awsvm default nonexistent_cfg
  [ "$status" -eq 2 ]

  run awsvm import
  [ "$status" -eq 1 ]

  run awsvm import /tmp/nonexistent_archive_xyz.tar.gz new_cfg
  [ "$status" -eq 1 ]

  awsvm archive example > /dev/null
  run awsvm import "$(awsvm prefix)/exports/example.tar.gz"
  [ "$status" -eq 1 ]
}
