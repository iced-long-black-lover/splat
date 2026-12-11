#!/usr/bin/env bash
# splat - builds, changes and destroys the whole platform with one command.
#
#   splat <init|plan|apply|destroy> [terraform args...]
#
# Each action runs on every stack in dependency order, and destroy runs in the
# reverse order. destroy keeps the shared stack unless it gets --clean-up.
# Before it runs, splat checks that each AWS profile in platform.yaml signs in
# to the account that platform.yaml gives for it.
set -euo pipefail

# Prints the directory this script lives in, following symlinks, so splat can be
# linked onto PATH and still find the stacks next to the real file.
script_dir() {
  local src="${BASH_SOURCE[0]}" dir
  while [[ -L "$src" ]]; do
    dir="$(cd -P "$(dirname "$src")" && pwd)"
    src="$(readlink "$src")"
    [[ "$src" == /* ]] || src="${dir}/${src}"
  done
  cd -P "$(dirname "$src")" && pwd
}

STACKS_DIR="$(script_dir)/stacks"
CONFIG_MODULE_DIR="$(script_dir)/modules/config"
BUILD_ORDER=("shared" "workload/dev" "workload/prd" "factory")
DESTROY_ORDER=("factory" "workload/prd" "workload/dev")

log() { printf '\033[1;34m==>\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
Usage: splat <action> [terraform args...]
       splat destroy [--clean-up] [terraform args...]

Actions:
  init      prepare every stack
  plan      show the changes for every stack
  apply     build or change every stack
  destroy   destroy the clusters: factory, workload/prd, then workload/dev.
            With --clean-up, also destroy the shared stack, which holds the
            ECR images and the DNS zone

Stacks run in this order: shared, workload/dev, workload/prd, factory.
USAGE
}

read_config() {
  terraform -chdir="$CONFIG_MODULE_DIR" console <<<"$1" | tr -d '"'
}

check_accounts() {
  local accounts entry name profile expected actual
  accounts=$(read_config 'join(" ", [for name, account in local.config.accounts : "${name}:${account.profile}:${account.id}"])') ||
    die "cannot read platform.yaml"
  for entry in $accounts; do
    IFS=: read -r name profile expected <<<"$entry"
    actual=$(aws sts get-caller-identity --profile "$profile" --query Account --output text 2>/dev/null) ||
      die "${name}: cannot sign in with the AWS profile '${profile}'"
    [[ "$actual" == "$expected" ]] ||
      die "${name}: the AWS profile '${profile}' signs in to account ${actual}, but platform.yaml expects ${expected}"
    log "${name}: profile '${profile}' signs in to the expected account"
  done
}

run_stack() {
  local stack=$1 action=$2
  shift 2
  if [[ "$action" == "init" ]]; then
    local backend_flags
    backend_flags=$(read_config 'join(" ", [for key, value in local.state_backend : "-backend-config=${key}=${value}"])') ||
      die "cannot read the state backend settings from platform.yaml"
    set -- "$@" $backend_flags
  fi
  log "${stack}: terraform ${action} $*"
  terraform -chdir="${STACKS_DIR}/${stack}" "$action" "$@"
}

[[ $# -gt 0 ]] || { usage; exit 1; }
action=$1
shift

case "$action" in
  init | plan | apply) stacks=("${BUILD_ORDER[@]}") ;;
  destroy)
    stacks=("${DESTROY_ORDER[@]}")
    if [[ "${1:-}" == "--clean-up" ]]; then
      stacks+=("shared")
      shift
    fi
    ;;
  -h | --help | help) usage; exit 0 ;;
  *) die "unknown action '${action}' (run splat help)" ;;
esac

command -v terraform >/dev/null || die "terraform is not installed"
command -v aws >/dev/null || die "the AWS CLI is not installed"
check_accounts

for stack in "${stacks[@]}"; do
  run_stack "$stack" "$action" "$@"
  if [[ "$action" == "plan" && "$stack" == "shared" && "$(terraform -chdir="${STACKS_DIR}/shared" output -json)" == "{}" ]]; then
    log "the other stacks read values from the shared stack, which is not built yet: run splat apply to build the platform"
    exit 0
  fi
done

if [[ "$action" == "apply" ]]; then
  log "done - point kubectl at the factory cluster with:"
  terraform -chdir="${STACKS_DIR}/factory" output -raw kubeconfig_command
  echo
fi
