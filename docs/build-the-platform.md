# Build the platform

Use this guide to build the platform in your AWS accounts. Before you build, change the account values of the author to your own. See [Change the account values](#change-the-account-values).

> [!TIP]
> The platform is designed to be torn down easily. Build the clusters when you work on the platform, and destroy them when you stop. See [Destroy the platform](#destroy-the-platform).

## Prerequisites

- Terraform `~> 1.15`, the AWS CLI and `kubectl`.
- Three AWS accounts: factory, dev and prod.
- An AWS CLI profile for each account. You set the profile names in [Change the account values](#change-the-account-values).
- In the factory account:
  - An S3 bucket for the Terraform state.
  - A GitHub OIDC provider for `https://token.actions.githubusercontent.com`.
- A Route53 hosted zone that you control, to be the parent of the platform zone.
- A GitHub personal access token for your GitHub organization.
- A Grafana Cloud stack, and its access token as a plain-text secret named `splat/platform/grafana-cloud` in Secrets Manager in the dev and prod accounts.

<!-- TODO(owner): list the exact GitHub token scopes or fine-grained permissions that ArgoCD needs. -->

## Change the account values

1. Fork this repo and the `splat-gitops` repo into your GitHub organization, and clone both forks.
2. Copy `platform.example.yaml` to `platform.yaml` at the root of this repo, and set your own values. Git ignores `platform.yaml`. See [Config](../infra/modules/config/README.md).
3. In the settings of your GitHub organization, add these variables. The CI workflows read them.

   | Variable | Value |
   | --- | --- |
   | `SPLAT_AWS_ACCOUNT_ID` | The factory account ID |
   | `SPLAT_AWS_REGION` | The region in `platform.yaml` |

4. In your fork of the GitOps repo, replace the values of the author with your own: the GitHub organization, the domain, the factory account ID and the region. Search all files for each value. You find the values of the author in `charts/kargo-pipeline/values.yaml` and in the `host` of `applications/prd.yaml`.
5. In your fork of the GitOps repo, set your Grafana Cloud usernames and endpoints in `environments/default/grafana-cloud-credentials/values.yaml` and `environments/default/k8s-monitoring/values.yaml`.
6. Commit and push the changes to your fork of the GitOps repo. ArgoCD reads it from GitHub.

## Install splat

From the root of this repo, link `infra/splat.sh` into a folder on your `PATH`:

```bash
ln -sf "$PWD/infra/splat.sh" ~/.local/bin/splat
splat help
```

## Build the platform

1. Prepare the stacks:

   ```bash
   splat init
   ```

2. Build the platform:

   ```bash
   splat apply
   ```

   The command builds the `shared`, `workload/dev`, `workload/prd` and `factory` stacks, in that order. For the reason, see [Terraform stacks](design/terraform-stacks.md). Terraform asks you to approve each of the four applies. To skip the approvals, run `splat apply -auto-approve`.

3. When Terraform asks for `git_pat`, type your GitHub personal access token. This prompt comes during the `factory` stack, at the end of the run.

4. At the end, the command prints a command that points `kubectl` at the factory cluster. Run that command, then make sure that `kubectl` reaches the cluster:

   ```bash
   kubectl get nodes
   ```

ArgoCD then installs the add-ons on each cluster from the GitOps repo. Terraform does not wait for this.

### Reach the clusters

Each stack prints the commands that you need. Run them from the root of this repo:

| To | Run |
| --- | --- |
| Point `kubectl` at the factory cluster | `terraform -chdir=infra/stacks/factory output -raw kubeconfig_command` |
| Point `kubectl` at the dev cluster | `terraform -chdir=infra/stacks/workload/dev output -raw kubeconfig_command` |
| Open a shell on the prod bastion | `terraform -chdir=infra/stacks/workload/prd output -raw bastion_connect_command` |
| Get the Kargo admin password | `terraform -chdir=infra/stacks/factory output -raw kargo_admin_password` |

The API of the prod cluster is private, so you reach it from the bastion. Run the bastion command with your prod profile.

## Daily use

`splat` runs one action on every stack:

| Command | What it does |
| --- | --- |
| `splat init` | Prepares every stack. Run it once after you clone the repo. |
| `splat plan` | Shows the changes for every stack. |
| `splat apply` | Builds or changes every stack. |
| `splat destroy` | Destroys the clusters and keeps the shared stack. |
| `splat destroy --clean-up` | Also destroys the shared stack, with its ECR images and DNS zone. |

> [!NOTE]
> What `splat plan` shows depends on what you have already built. The other stacks read values that the shared stack makes when you apply it. If the shared stack is not built, `splat plan` shows only the shared stack and then stops. After you build the shared stack, `splat plan` shows every stack.

## Destroy the platform

> [!TIP]
> To stop paying for the clusters but keep your ECR images and the DNS zone, run `splat destroy`. It destroys the `factory`, `workload/prd` and `workload/dev` stacks, in that order, and keeps the `shared` stack. To build the clusters again, run `splat apply`.

> [!WARNING]
> The command below deletes all the images in the ECR registry and the platform hosted zone with all its DNS records. You cannot undo it.

```bash
splat destroy --clean-up
```

The command destroys the clusters, and then destroys the `shared` stack.
