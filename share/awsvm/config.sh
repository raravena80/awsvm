#!/usr/bin/env bash

# Portable realpath resolution without relying on non-standard `readlink -f` on macOS
__awsvm_realpath() {
  local target="$1"
  if [ -z "$target" ]; then
    return 1
  fi
  if [ -d "$target" ]; then
    (cd "$target" 2>/dev/null && pwd -P)
    return $?
  fi
  local dir
  dir="$(dirname "$target")"
  local base
  base="$(basename "$target")"
  if [ -d "$dir" ]; then
    echo "$(cd "$dir" 2>/dev/null && pwd -P)/$base"
    return 0
  fi
  echo "$target"
}
export -f __awsvm_realpath

__awsvm_config() {
  configurations="configurations"
  current_path="$_AWSVM_ROOT/current"
  default_path="$_AWSVM_ROOT/$configurations/default"

  mkdir -p "$_AWSVM_ROOT/$configurations"
  mkdir -p "$_AWSVM_ROOT/exports"

  config="${1:-}"
  if [[ -z "$config" ]]; then
    if [[ -L "$current_path" ]]; then
      config="$(readlink "$current_path" | sed "s|^$configurations/||; s|^$_AWSVM_ROOT/$configurations/||")"
    else
      config=""
    fi
  fi

  if [[ "$config" == "default" ]]; then
    if [[ -L "$default_path" ]]; then
      config="$(readlink "$default_path" | sed "s|^$configurations/||; s|^$_AWSVM_ROOT/$configurations/||")"
    else
      config=""
    fi
  fi

  config_path="$configurations/$config"
  return 0
}
export -f __awsvm_config

# Parse INI file value robustly (supporting flexible whitespace around '=')
__awsvm_get_ini_value() {
  local file="$1"
  local profile="$2"
  local key="$3"
  if [ ! -f "$file" ]; then
    return 0
  fi
  local is_config_file
  is_config_file="$(basename "$file")"
  local section
  if [ "$is_config_file" = "config" ] && [ "$profile" != "default" ]; then
    section="[profile $profile]"
  else
    section="[$profile]"
  fi

  awk -v section="$section" -v key="$key" '
    {
      line = $0
      sub(/^[ \t]+/, "", line)
      sub(/[ \t\r]+$/, "", line)
    }
    line == section { in_section=1; next }
    line ~ /^\[.*\]$/ { in_section=0; next }
    in_section && line ~ "^" key "[ \t]*=" {
      sub("^" key "[ \t]*=[ \t]*", "", line)
      sub(/^["'\'']/, "", line)
      sub(/["'\'']$/, "", line)
      print line
      exit
    }
  ' "$file"
}
export -f __awsvm_get_ini_value

# Find the nearest .awsvm file walking up from current directory
__awsvm_find_local_file() {
  local dir
  dir="$(pwd -P 2>/dev/null || pwd)"
  while [ -n "$dir" ] && [ "$dir" != "/" ]; do
    if [ -f "$dir/.awsvm" ]; then
      echo "$dir/.awsvm"
      return 0
    fi
    dir="$(dirname "$dir")"
  done
  if [ -f "/.awsvm" ]; then
    echo "/.awsvm"
    return 0
  fi
  return 1
}
export -f __awsvm_find_local_file

# List profiles available inside a configuration directory
__awsvm_list_profiles() {
  local cfg_dir="$1"
  if [ ! -d "$cfg_dir" ]; then
    return 0
  fi
  {
    if [ -f "$cfg_dir/credentials" ]; then
      awk '/^\[.*\]$/ { gsub(/^\[|\]$/, "", $0); print $0 }' "$cfg_dir/credentials"
    fi
    if [ -f "$cfg_dir/config" ]; then
      awk '/^\[.*\]$/ { gsub(/^\[|\]$/, "", $0); sub(/^profile[ \t]+/, "", $0); print $0 }' "$cfg_dir/config"
    fi
  } | sort -u
}
export -f __awsvm_list_profiles
