#!/usr/bin/env bats

setup() {
  awsvm default example > /dev/null
  awsvm use example > /dev/null
}

teardown() {
  awsvm delete cmd_test > /dev/null 2>&1 || true
  awsvm delete cmd_renamed > /dev/null 2>&1 || true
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

@test "shorthand awsvm <config_name> switches active config" {
  awsvm create cmd_test > /dev/null
  awsvm use example > /dev/null

  run awsvm cmd_test
  [ "$status" -eq 0 ]
  [[ "$output" == *'Using aws config "cmd_test"'* ]]

  run awsvm current
  [ "$output" = "cmd_test" ]
}

@test "edit command validates arguments and EDITOR" {
  run env EDITOR="" awsvm edit example
  [ "$status" -ne 0 ]

  run env EDITOR="true" awsvm edit example
  [ "$status" -eq 0 ]
}

@test "help and commands subcommands succeed" {
  run awsvm help
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: awsvm <command>"* ]]

  run awsvm help export
  [ "$status" -eq 0 ]
  [[ "$output" == *"Usage: awsvm export"* ]]

  run awsvm commands
  [ "$status" -eq 0 ]
  [[ "$output" == *"inventory"* ]]
  [[ "$output" == *"mcp"* ]]
  [[ "$output" == *"schema"* ]]

  run awsvm completions use
  [ "$status" -eq 0 ]
  [[ "$output" == *"example"* ]]
}
