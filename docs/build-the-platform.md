# Build the platform

Use this guide to build the platform in your AWS accounts. Before you build, change the account values of the author to your own. See [Change the account values](#change-the-account-values).

> [!TIP]
> The platform is designed to be torn down easily. Build the clusters when you work on the platform, and destroy them when you stop. See [Save cost](#save-cost).

## Prerequisites

- Terraform `~> 1.15`, the AWS CLI and `kubectl`.
- Three AWS accounts: factory, dev and prod. You can add prod later.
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

Do one of these, from the root of this repo:

- Link `infra/splat.sh` into a folder on your `PATH`:

  ```bash
  mkdir -p ~/.local/bin
  ln -sf "$PWD/infra/splat.sh" ~/.local/bin/splat   # ~/.local/bin must be on your PATH
  ```

- Add an alias to your shell profile:

  ```bash
  echo "alias splat=\"$PWD/infra/splat.sh\"" >> ~/.zshrc
  ```

## Build the factory and dev

1. Run the bootstrap command:

   ```bash
   splat bootstrap
   ```

   The command runs `init` and `apply` on the `shared`, `workload/dev` and `factory` stacks, in that order. For the reason, see [Terraform stacks](design/terraform-stacks.md).

   Terraform asks you to approve each of the three applies. To skip the approvals, run `splat bootstrap -auto-approve`.

2. When Terraform asks for `git_pat`, type your GitHub personal access token. This prompt comes during the `factory` stack, at the end of the run.

3. At the end, the command prints a command that points `kubectl` at the factory cluster. Run that command.

4. Make sure that `kubectl` reaches the factory cluster:

   ```bash
   kubectl get nodes
   ```

5. Optional: get the Kargo admin password:

   ```bash
   splat factory output -raw kargo_admin_password
   ```

To print the `kubectl` command again, run `splat factory output -raw kubeconfig_command`. For the dev cluster, run `splat workload output -raw kubeconfig_command`.

ArgoCD then installs the add-ons on each cluster from the GitOps repo. Terraform does not wait for this.

## Add prod

The bootstrap builds the dev environment only. The factory registers each workload environment that has a cluster in its state, so it registers prod after you build it.

1. Build the prod workload stack:

   ```bash
   splat -e prd workload apply
   ```

2. Apply the factory stack again. This registers the prod cluster with ArgoCD and connects the factory and prod networks:

   ```bash
   splat factory apply
   ```

The API of the prod cluster is private. To reach it, open a shell on the bastion with the command that `splat -e prd workload output -raw bastion_connect_command` prints. Run it with your prod profile.

## Daily use

`splat` uses the same commands as the Terraform CLI:

```
splat [-e <env>] <target> <terraform command> [terraform args...]
```

- Targets: `shared`, `factory` and `workload`. Each target is one stack.
- Commands: any Terraform command, for example `init`, `plan`, `show`, `apply`, `output` or `destroy`. `diff` is an alias for `plan`. `splat` sends all the arguments after the command to Terraform with no change. Run `init` through `splat`: it adds the state backend settings from `platform.yaml`.
- Environment: `-e <env>` or the `SPLAT_ENV` variable selects the `infra/stacks/workload/<env>/` folder for the `workload` target. The values are `dev` and `prd`. The default is `dev`.

Examples:

```bash
splat factory plan
splat workload apply -auto-approve
splat -e prd workload show
splat factory output -raw kubeconfig_command
```

## Save cost

To stop paying for the clusters, destroy the factory and workload stacks and keep the shared stack.

1. Destroy the factory stack:

   ```bash
   splat factory destroy
   ```

2. If you added prod, destroy the prod workload stack:

   ```bash
   splat -e prd workload destroy
   ```

3. Destroy the dev workload stack:

   ```bash
   splat workload destroy
   ```

To build the stacks again:

1. If you want prod, build the prod workload stack first:

   ```bash
   splat -e prd workload apply
   ```

   The factory then registers prod in the next step, so you do not have to apply it twice.

2. Run `splat bootstrap`.

## Destroy the platform

Destroy the stacks in the reverse of the build order:

1. Destroy the factory stack:

   ```bash
   splat factory destroy
   ```

2. If you added prod, destroy the prod workload stack:

   ```bash
   splat -e prd workload destroy
   ```

3. Destroy the dev workload stack:

   ```bash
   splat workload destroy
   ```

4. Delete all images from the ECR registry. In the Amazon ECR console of the factory account, open the `splat-factory-artifacts-registry` and `splat-factory-backstage` repositories, select all images and delete them.

   The ECR repositories have no `force_delete` setting, so Terraform cannot destroy them while they hold images.

WARNING: The next step destroys the ECR registry, and the platform hosted zone with all its DNS records. You cannot undo this step.

5. Destroy the shared stack:

   ```bash
   splat shared destroy
   ```
