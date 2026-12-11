#!/usr/bin/env bash
# splat - a thin Terraform wrapper for the platform stacks.
#
# It mirrors the terraform CLI, so anything terraform accepts works here:
#   splat <target> <terraform command> [terraform args...]
# The wrapper only adds what terraform cannot know: which stack directories a
# target means and the order to run them in. Workload stacks live in one
# directory per environment, stacks/workload/<env>/, picked with -e.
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
VALID_ENVS=("dev" "prd")
env="${SPLAT_ENV:-dev}"

# Dependency order - each stack reads remote state from the ones before it.
# The workload entry is resolved to stacks/workload/<env> by resolve_stack.
BOOTSTRAP_ORDER=("shared" "workload" "factory")

log() { printf '\033[1;34m==>\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
Usage: splat [-e <env>] <target> <command> [terraform args...]
       splat [-e <env>] bootstrap [terraform apply args...]

Targets:
  shared                stacks/shared - ECR, GitHub Actions role, preview DNS zone
  factory               stacks/factory - network, factory cluster and ArgoCD
  workload              stacks/workload/<env> - network and workload cluster

Commands:
  Any terraform command - init, plan, show, apply, output, destroy, ...
  diff is an alias for plan. Extra arguments go to terraform unchanged.

Bootstrap:
  Runs init and apply on every stack in dependency order:
  shared, workload, factory
  To tear down, destroy in reverse: factory, workload, then shared.

Options:
  -e, --env <env>   workload environment - selects stacks/workload/<env>/
                    (default: $SPLAT_ENV, or dev)

Examples:
  splat factory plan
  splat -e dev workload apply -auto-approve
  splat factory output -raw kubeconfig_command
  splat bootstrap -auto-approve
USAGE
}

# Sets `stack` to the stack directory a target means. It sets a variable rather than
# printing, so die exits the script instead of a subshell.
# The workload target resolves to the selected environment's directory.
resolve_stack() {
  case "$1" in
    shared | factory) stack=$1 ;;
    workload) stack="workload/${env}" ;;
    *) die "unknown target '$1' (run splat help)" ;;
  esac
}

read_backend_flags() {
  local flags
  flags=$(terraform -chdir="$CONFIG_MODULE_DIR" console <<<'join(" ", [for key, value in local.state_backend : "-backend-config=${key}=${value}"])')
  printf '%s' "${flags//\"/}"
}

# Runs one terraform command against one stack directory.
run_stack() {
  local stack=$1 command=$2
  shift 2
  local dir="${STACKS_DIR}/${stack}"

  [[ -d "$dir" ]] || die "stack directory not found: ${dir}"
  if [[ "$command" == "init" ]]; then
    local backend_flags
    backend_flags=$(read_backend_flags) || die "cannot read the backend settings from platform.yaml"
    log "${stack}: backend settings read from platform.yaml"
    set -- "$@" $backend_flags
  fi
  log "${stack}: terraform ${command} $*"
  terraform -chdir="$dir" "$command" "$@"
}

bootstrap() {
  log "bootstrap: start [env ${env}]"
  local target stack
  for target in "${BOOTSTRAP_ORDER[@]}"; do
    resolve_stack "$target"
    run_stack "$stack" init
    run_stack "$stack" apply "$@"
  done
  log "bootstrap: done - point kubectl at the factory cluster with:"
  terraform -chdir="${STACKS_DIR}/factory" output -raw kubeconfig_command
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

[[ $# -gt 0 ]] || die "missing terraform command (e.g. splat ${target} plan)"
command=$1
shift
[[ "$command" == "diff" ]] && command="plan"

resolve_stack "$target"
run_stack "$stack" "$command" "$@"
