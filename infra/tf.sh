#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

FACTORY_PROFILE="${FACTORY_PROFILE:-factory}"
DEFAULT_ENV="${DEFAULT_ENV:-dev}"
VALID_ENVS=("dev" "prd")

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
Usage: ./tf.sh <command> [environment]

Factory (management account):
  init             initialise both factory stacks
  plan             plan both factory stacks
  up               apply persistent, then ephemeral
  down             destroy ephemeral only
  nuke             destroy ephemeral and persistent

Workload (environment defaults to dev):
  workload-init    [env]
  workload-plan    [env]
  workload-up      [env]
  workload-down    [env]

Overrides:
  FACTORY_PROFILE    aws profile for the factory account (default: factory)
  WORKLOAD_PROFILE   aws profile for the workload account (default: workload-<env>)
USAGE
}

factory() {
  local stack=$1 action=$2
  log "factory/${stack}: ${action} [profile ${FACTORY_PROFILE}]"
  AWS_PROFILE="$FACTORY_PROFILE" terraform -chdir="factory/${stack}" "$action"
}

workload() {
  local action=$1 env=$2
  local dir="workload/persistent"

  local known=false
  for valid in "${VALID_ENVS[@]}"; do
    [[ "$env" == "$valid" ]] && known=true
  done
  $known || die "unknown environment '${env}' (expected: ${VALID_ENVS[*]})"

  local profile="${WORKLOAD_PROFILE:-workload-${env}}"
  log "workload/persistent: ${action} [env ${env}, profile ${profile}]"

  if [[ "$action" != "init" ]]; then
    AWS_PROFILE="$profile" terraform -chdir="$dir" workspace select -or-create "$env"
  fi

  AWS_PROFILE="$profile" terraform -chdir="$dir" "$action"
}

command="${1:-}"
environment="${2:-$DEFAULT_ENV}"

case "$command" in
  init)
    factory persistent init
    factory ephemeral init
    ;;
  plan)
    factory persistent plan
    factory ephemeral plan
    ;;
  up)
    factory persistent apply
    factory ephemeral apply
    log "refresh kubeconfig with:"
    AWS_PROFILE="$FACTORY_PROFILE" terraform -chdir=factory/ephemeral output -raw kubeconfig_command
    ;;
  down)
    factory ephemeral destroy
    ;;
  nuke)
    factory ephemeral destroy
    factory persistent destroy
    ;;
  workload-init) workload init "$environment" ;;
  workload-plan) workload plan "$environment" ;;
  workload-up) workload apply "$environment" ;;
  workload-down) workload destroy "$environment" ;;
  ""|help|-h|--help) usage ;;
  *) die "unknown command '${command}' (run ./tf.sh help)" ;;
esac
