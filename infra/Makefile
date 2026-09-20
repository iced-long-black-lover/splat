# Two-stack Terraform. `down` is the cost-saving lever: it destroys only the
# hourly-billed ephemeral stack and leaves persistent networking/IAM intact.

.PHONY: init plan up down nuke fmt

init:
	terraform -chdir=persistent init
	terraform -chdir=ephemeral init

plan:
	terraform -chdir=persistent plan
	terraform -chdir=ephemeral plan

# Persistent first - ephemeral reads its outputs and cannot plan without them.
up:
	terraform -chdir=persistent apply
	terraform -chdir=ephemeral apply
	@echo "Refresh kubeconfig:"
	@terraform -chdir=ephemeral output -raw kubeconfig_command

# The one you run when you stop working for the day.
down:
	terraform -chdir=ephemeral destroy

# Tears down networking and IAM too. Rarely what you want.
nuke: down
	terraform -chdir=persistent destroy

fmt:
	terraform fmt -recursive
