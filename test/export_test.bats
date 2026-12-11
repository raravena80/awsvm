#!/usr/bin/env bats

setup() {
  awsvm_root=$(awsvm prefix)
  rm -f "$awsvm_root/configurations/example/credentials" "$awsvm_root/configurations/example/config"
  touch "$awsvm_root/configurations/example/knife.rb"
  touch "$awsvm_root/configurations/example/myuser.pem"
  touch "$awsvm_root/configurations/example/myvalidator.pem"
}

teardown() {
  awsvm_root=$(awsvm prefix)
  rm -f "$awsvm_root/configurations/example/credentials" "$awsvm_root/configurations/example/config"
  rm -f "$awsvm_root/exports/example.tar.gz"
}

@test "should have the exports directory" {
  awsvm_root=$(awsvm prefix)

  [ -d "$awsvm_root/exports" ]
}

@test "should create a tar file for the export" {
  awsvm_root=$(awsvm prefix)
  run awsvm export example

  [ "$status" -eq 0 ]
  [ "$output" = "Exporting: example" ]
  [ -f "$awsvm_root/exports/example.tar.gz" ]
}

@test "should ignore key files by default" {
  awsvm_root=$(awsvm prefix)
  run awsvm export example

  [ "$status" -eq 0 ]

  tempfile=$(mktemp -t awsvm-export-ignore-keys.XXXXXXXXXX)
  rm "$tempfile"
  mkdir -p "$tempfile"
  pushd "$tempfile" > /dev/null
  tar xzf "$awsvm_root/exports/example.tar.gz"

  [ -f "knife.rb" ]
  [ ! -f "myuser.pem" ]
  [ ! -f "myvalidator.pem" ]

  popd > /dev/null
  rm -rf "$tempfile"
}

@test "should be able to include key files" {
  awsvm_root=$(awsvm prefix)
  run awsvm export example --include-keys

  [ "$status" -eq 0 ]

  tempfile=$(mktemp -t awsvm-export-ignore-keys.XXXXXXXXXX)
  rm "$tempfile"
  mkdir -p "$tempfile"
  pushd "$tempfile" > /dev/null
  tar xzf "$awsvm_root/exports/example.tar.gz"

  [ -f "knife.rb" ]
  [ -f "myuser.pem" ]
  [ -f "myvalidator.pem" ]

  popd > /dev/null
  rm -rf "$tempfile"
}

@test "should export environment variables when AWS credentials/config files exist" {
  awsvm_root=$(awsvm prefix)
  cat > "$awsvm_root/configurations/example/credentials" <<EOF
[default]
aws_access_key_id = AKIAIOSFODNN7EXAMPLE
aws_secret_access_key = wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY
EOF
  cat > "$awsvm_root/configurations/example/config" <<EOF
[default]
region = us-west-2
[profile fallback]
aws_access_key_id = AKIAFALLBACK
aws_secret_access_key = SECRETFALLBACK
aws_session_token = TOKENFALLBACK
region = eu-central-1
EOF

  run awsvm export example
  [ "$status" -eq 0 ]
  [[ "$output" == *'export AWS_PROFILE="default"'* ]]
  [[ "$output" == *'export AWS_ACCESS_KEY_ID="AKIAIOSFODNN7EXAMPLE"'* ]]
  [[ "$output" == *'export AWS_SECRET_ACCESS_KEY="wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"'* ]]
  [[ "$output" == *'export AWS_DEFAULT_REGION="us-west-2"'* ]]

  run awsvm export example fallback --env
  [ "$status" -eq 0 ]
  [[ "$output" == *'export AWS_PROFILE="fallback"'* ]]
  [[ "$output" == *'export AWS_ACCESS_KEY_ID="AKIAFALLBACK"'* ]]
  [[ "$output" == *'export AWS_SESSION_TOKEN="TOKENFALLBACK"'* ]]
  [[ "$output" == *'export AWS_DEFAULT_REGION="eu-central-1"'* ]]

  run awsvm export --help
  [ "$status" -eq 0 ]
}
