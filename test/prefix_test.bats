#!/usr/bin/env bats

@test "should print the awsvm root" {
  run awsvm prefix

  [ "$status" -eq 0 ]
  expected="${CODE_PATH:-${TRAVIS_BUILD_DIR:-/root/.awsvm}}"
  [ "$output" = "$expected" ]
}
