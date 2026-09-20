# Self-Service-AWS-Developer-Platform

An internal platform that abstracts away the heavy-lifting part of deploying an application, allow developers to focus on the business logic.

## Tech Stack

- Terraform - Infrastructure as Code (IaC)
- Cloud Provider - AWS
- CI/CD - ArgoCD, Kubernetes

## Infrastructure

Terraform is split into two independently appliable stacks, so the expensive half can be destroyed whenever nobody is working on it.

```
infra/
├── Makefile          # init / plan / up / down / nuke
├── persistent/       # VPC, subnets, IAM - free to keep, painful to recreate
└── ephemeral/        # EKS control plane - billed hourly, safe to destroy
```

`ephemeral` reads `persistent` via `terraform_remote_state`, which also enforces ordering - ephemeral cannot plan until persistent is applied. `persistent/outputs.tf` is the only contract between them.

```sh
make -C infra init    # once
make -C infra up      # start working
make -C infra down    # stop working - destroys ONLY the ephemeral stack
```

The rule for placing a resource is cost, not lifecycle: if it is billed by the hour, it belongs in `ephemeral`. Today that is just the EKS control plane (~USD 0.10/hour); NAT gateways and node groups must land there too when added.

- The cluster endpoint and CA change on every rebuild - `make up` prints the `aws eks update-kubeconfig` command to re-run.
- Anything living only in-cluster dies with it, ArgoCD included. Its config has to be declared in Git to survive a `down`.
- State is local and untracked. Move both stacks to a shared S3 backend before a second person touches this; `ephemeral/data.tf` documents the swap.
