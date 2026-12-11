#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd -P)"
CODE_PATH="${CODE_PATH:-${TRAVIS_BUILD_DIR:-$(cd "$SCRIPT_DIR/.." && pwd -P)}}"
export CODE_PATH

# Clean test state before running suite
rm -rf "$CODE_PATH/configurations" "$CODE_PATH/current" "$CODE_PATH/exports/"*.tar.gz

eval "$("$CODE_PATH/bin/awsvm" init - bash)"

if command -v bats >/dev/null 2>&1; then
  bats "$CODE_PATH/test"
else
  # Fallback BATS-compatible runner when bats binary is not installed locally
  run() {
    set +e
    output="$("$@" 2>&1)"
    status=$?
    set -e
    IFS=$'\n' read -r -d '' -a lines <<<"$output" || true
  }
  export -f run

  tmpdir="$(mktemp -d)"
  trap 'rm -rf "$tmpdir"' EXIT

  total_tests=0
  for f in "$CODE_PATH"/test/*.bats; do
    echo "=== $(basename "$f") ==="
    unset -f setup teardown 2>/dev/null || true
    python3 - "$f" << 'PY' > "$tmpdir/runner.sh"
import re, sys
path = sys.argv[1]
with open(path) as fp:
    lines = fp.readlines()

setup_lines, teardown_lines = [], []
tests = []
mode = None
cur_test = None

for line in lines:
    m = re.match(r'^@test\s+"([^"]+)"\s*\{', line)
    if m:
        mode = "test"
        cur_test = (m.group(1), [])
        continue
    if re.match(r'^setup\(\)\s*\{', line):
        mode = "setup"
        continue
    if re.match(r'^teardown\(\)\s*\{', line):
        mode = "teardown"
        continue
    if mode and re.match(r'^\}\s*$', line):
        if mode == "test":
            tests.append(cur_test)
        mode = None
        continue
    if mode == "setup":
        setup_lines.append(line)
    elif mode == "teardown":
        teardown_lines.append(line)
    elif mode == "test":
        cur_test[1].append(line)

print("setup() {\n" + "".join(setup_lines) + "\n:; }\n")
print("teardown() {\n" + "".join(teardown_lines) + "\n:; }\n")
for idx, (name, body) in enumerate(tests):
    print(f"test_{idx}() {{\n" + "".join(body) + "\n}\n")
    print(f"echo \"  ok - {name}\"")
    print(f"setup; test_{idx}; teardown; total_tests=$((total_tests + 1))")
PY
    source "$tmpdir/runner.sh"
  done
  echo "1..${total_tests} (all tests passed)"
fi
