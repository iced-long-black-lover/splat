# Workload

These stacks build the workload clusters, where the apps run. There is one stack for each environment, `dev` and `prd`, and each environment has its own AWS account. Argo CD in the factory deploys the apps and add-ons to these clusters.

Apply them after the `shared` stack and before the `factory` stack. See [Terraform stacks](../../../docs/design/terraform-stacks.md).

## Account Guard

Each stack runs only against the account of its own environment. If the AWS profile points to another account, Terraform stops before it changes anything, so a wrong profile cannot change another environment.

## Remote State Dependencies

Each stack reads the ECR repository, the hosted zone and its environment's DNS role from the `shared` stack through `terraform_remote_state`.

The factory reads the outputs of each stack to register its cluster with Argo CD and to peer with the production VPC.

## Environments

| | dev | prd |
|---|---|---|
| Node group | 1 node | 2 nodes |
| API endpoint | Public | Private |
| Bastion | No | Yes |
| Private subnets | `/19` | `/20` |
| Domains | `dev.<zone>`, `preview.<zone>` | `<zone>` |
| Secret prefixes | `splat/dev/`, `splat/preview/`, `splat/platform/` | `splat/prd/`, `splat/platform/` |

- Development uses one node to keep the cost low, and node autoscaling adds nodes when pods need them. Production uses two nodes across the two zones for availability.
- The API server of the production cluster is private for better security. Admins reach it through the bastion, and Argo CD reaches it from the factory VPC through the peering.
- Development also runs the pull request previews, so it has the preview domain and can read the preview secrets.

## Add-ons

Both clusters run the same add-ons. The stack exports their AWS settings in the `addon_settings` output, which the factory turns into annotations on the cluster's registration. See [How add-ons get their AWS settings](../../../docs/architecture.md#how-add-ons-get-their-aws-settings).

- Each domain gets its own gateway listener and wildcard certificate.
- Each environment's external-dns has its own TXT owner ID, so it only manages its own records in the shared hosted zone and never changes or deletes the records of another environment.
