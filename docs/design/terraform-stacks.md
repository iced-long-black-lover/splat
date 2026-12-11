# Split the Terraform stacks by owner

## Context

The Terraform code of the platform is split into stacks. Each stack has its own state file. A stack reads the outputs of other stacks through remote state. If two stacks read each other, you cannot apply either of them first.

## Decision

The platform has three kinds of stack:

| Stack | Holds | Reads from |
| --- | --- | --- |
| `shared` | Resources that both sides use: ECR, the GitHub Actions role, the preview DNS zone and its role | Nothing |
| `workload/<env>` | The network and EKS cluster of the environment, and the preview add-on roles in dev | `shared`, in dev only, for the preview zone and the DNS role |
| `factory` | The network and EKS cluster of the factory, ArgoCD, and the registration of the workload clusters | `shared` and the workload stacks |

## Why

The factory is one stack, and each environment is one stack. You create and destroy each one as one unit. The resources that both sides need are in `shared`. Thus every dependency points in one direction. Without `shared`, the factory would read the workload clusters, and the workloads would read the DNS zone of the factory. You could apply neither stack first.

## Consequences

You must apply the stacks in this order:

1. `shared`. It reads nothing.
2. `workload/<env>`. In dev, it reads the preview zone and the DNS role from `shared`. The prd stack reads no other stack.
3. `factory`. It reads the ECR registry from `shared` for Kargo. It also reads the endpoints, the ArgoCD deploy roles and the preview add-on settings of the workload clusters, and registers the clusters with ArgoCD.

`splat bootstrap` uses this order. To remove the platform, destroy the stacks in the reverse order: `factory`, each `workload/<env>`, then `shared`.

You can destroy the factory and workload stacks and build them again with no change to `shared`. This lets you remove the clusters to save cost, and keep the registry, the DNS zone and the CI role.
