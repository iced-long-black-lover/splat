#!/usr/bin/env bash
# ssdp - a thin Terraform wrapper for the platform stacks.
#
# It mirrors the terraform CLI, so anything terraform accepts works here:
#   ssdp <target> <terraform command> [terraform args...]
# The wrapper only adds what terraform cannot know: which stack directories a
# target means and the order to run them in. Workload stacks live in one
# directory per environment, stacks/workload/<env>/, picked with -e.
set -euo pipefail

# Prints the directory this script lives in, following symlinks, so ssdp can be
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
VALID_ENVS=("dev" "prd")
env="${SSDP_ENV:-dev}"

# Dependency order - each stack reads remote state from the ones before it.
# Workload entries are resolved to stacks/workload/<env>/... by resolve_stacks.
BOOTSTRAP_ORDER=("factory/persistent" "workload/persistent" "workload/ephemeral" "factory/ephemeral")

log() { printf '\033[1;34m==>\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
Usage: ssdp [-e <env>] <target> <command> [terraform args...]
       ssdp [-e <env>] bootstrap [terraform apply args...]

Targets:
  factory               factory/persistent, then factory/ephemeral
  factory/persistent
  factory/ephemeral
  workload              workload/persistent, then workload/ephemeral
  workload/persistent   stacks/workload/<env>/persistent
  workload/ephemeral    stacks/workload/<env>/ephemeral

Commands:
  Any terraform command - init, plan, show, apply, output, destroy, ...
  diff is an alias for plan. Extra arguments go to terraform unchanged.
  On a target with both layers, destroy runs the ephemeral layer first.

Bootstrap:
  Runs init and apply on every stack in dependency order:
  factory/persistent, workload/persistent, workload/ephemeral, factory/ephemeral

Options:
  -e, --env <env>   workload environment - selects stacks/workload/<env>/
                    (default: $SSDP_ENV, or dev)

Examples:
  ssdp factory plan
  ssdp -e dev workload/ephemeral apply -auto-approve
  ssdp factory/ephemeral output -raw kubeconfig_command
  ssdp bootstrap -auto-approve
USAGE
}

# Sets `stacks` to the stack directories a target covers, in apply order.
# Workload targets resolve to the selected environment's directory.
resolve_stacks() {
  case "$1" in
    factory) stacks=("factory/persistent" "factory/ephemeral") ;;
    factory/persistent | factory/ephemeral) stacks=("$1") ;;
    workload) stacks=("workload/${env}/persistent" "workload/${env}/ephemeral") ;;
    workload/persistent | workload/ephemeral) stacks=("workload/${env}/${1#workload/}") ;;
    *) die "unknown target '$1' (run ssdp help)" ;;
  esac
}

# Runs one terraform command against one stack directory.
run_stack() {
  local stack=$1 command=$2
  shift 2
  local dir="${STACKS_DIR}/${stack}"

  [[ -d "$dir" ]] || die "stack directory not found: ${dir}"
  log "${stack}: terraform ${command} $*"
  terraform -chdir="$dir" "$command" "$@"
}

bootstrap() {
  log "bootstrap: start [env ${env}]"
  local target stack
  for target in "${BOOTSTRAP_ORDER[@]}"; do
    resolve_stacks "$target"
    stack=${stacks[0]}
    run_stack "$stack" init
    run_stack "$stack" apply "$@"
  done
  log "bootstrap: done - point kubectl at the factory cluster with:"
  terraform -chdir="${STACKS_DIR}/factory/ephemeral" output -raw kubeconfig_command
  echo
}

# Global options come before the target, like terraform's -chdir.
while [[ $# -gt 0 ]]; do
  case "$1" in
    -e | --env)
      [[ $# -ge 2 ]] || die "$1 needs a value"
      env=$2
      shift 2
      ;;
    -h | --help | help)
      usage
      exit 0
      ;;
    *) break ;;
  esac
done

[[ " ${VALID_ENVS[*]} " == *" ${env} "* ]] || die "unknown environment '${env}' (expected: ${VALID_ENVS[*]})"
[[ $# -gt 0 ]] || { usage; exit 1; }

target=$1
shift

if [[ "$target" == "bootstrap" ]]; then
  bootstrap "$@"
  exit 0
fi

[[ $# -gt 0 ]] || die "missing terraform command (e.g. ssdp ${target} plan)"
command=$1
shift
[[ "$command" == "diff" ]] && command="plan"

resolve_stacks "$target"

# Tear down in reverse - the ephemeral layer reads the persistent layer's state.
if [[ "$command" == "destroy" && ${#stacks[@]} -gt 1 ]]; then
  stacks=("${stacks[1]}" "${stacks[0]}")
fi

for stack in "${stacks[@]}"; do
  run_stack "$stack" "$command" "$@"
done
