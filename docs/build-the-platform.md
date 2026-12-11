# Build the platform

Use this guide to build the platform in your AWS accounts, operate it each day and destroy it. The factory account runs ArgoCD and Kargo and holds the image registry. See [Architecture](architecture.md). The `splat` command runs Terraform on the stacks of this repo in the correct order.

The code contains the AWS accounts, the domain and the GitHub organization of the author. Before you build the platform in your own accounts, change these values. See [Change the account values](#change-the-account-values).

## Prerequisites

- Three AWS accounts: one for the factory, one for dev and one for prod. You can build prod later.
- Terraform `~> 1.15`.
- The AWS CLI.
- `kubectl`.
- These AWS profiles:

  | Profile | Account |
  | --- | --- |
  | `personal-management` | The factory account. |
  | `personal-dev` | The dev workload account. |
  | `personal-prd` | The prod workload account. |

- An S3 bucket in the factory account for the Terraform state. Terraform does not make this bucket.
- A GitHub OIDC provider for `https://token.actions.githubusercontent.com` in the factory account. The `shared` stack reads this provider, and does not make it.
- A Route53 hosted zone that you control. The `shared` stack makes a child zone and adds an `NS` record for it into this zone.
- A GitHub personal access token. ArgoCD uses the token to read the repos and the pull requests of the GitHub organization. `splat bootstrap` asks for it.

<!-- TODO(owner): list the exact GitHub token scopes or fine-grained permissions that ArgoCD needs. -->

Each workload stack accepts only its own AWS account. If the `personal-dev` or `personal-prd` profile points to a different account, Terraform stops before it changes anything. The `shared` and `factory` stacks do not do this check. Make sure that the `personal-management` profile points to the factory account.

## Change the account values

Do this step only if you build the platform in accounts that are not the accounts of the author.

The GitOps repo and this repo both contain values of the author. First, make a copy of the GitOps repo in your GitHub organization. ArgoCD reads the repo from GitHub, so change these values in your copy and push the changes:

| File | Value |
| --- | --- |
| `applications/pr-preview.yaml` | The factory account ID `418272797740` in the image path |
| `factory/kargo.yaml` | The factory account ID `418272797740` in the Kargo controller role |
| All files | Each `iced-long-black-lover` and `tkpham.com` |

Then change these values in this repo:

| File | Value |
| --- | --- |
| Each `terraform.tf` in `infra/stacks/`, and `infra/stacks/factory/main.tf` and `infra/stacks/workload/dev/main.tf` | The state bucket `platform-state-418272797740-ap-southeast-2-an` |
| `infra/stacks/workload/dev/locals.tf`, `infra/stacks/workload/prd/locals.tf` | `account_id` and `management_account_id` |
| `infra/stacks/shared/locals.tf` | `workload_account_ids` |
| `infra/stacks/shared/main.tf` | The GitHub organization in `repo:iced-long-black-lover@333636200/*:*`, the zone name `splat.tkpham.com` and the parent zone ID `Z00976962HIKMBIBL8734` |
| `infra/stacks/workload/dev/outputs.tf` | The domains `preview.splat.tkpham.com`, `dev.splat.tkpham.com` and `splat.tkpham.com` |
| `infra/stacks/factory/main.tf` | `git_credentials_url` and `git_username` |
| `infra/stacks/factory/variables.tf` | `gitops_repo_url`. Set it to the URL of your copy of the GitOps repo. |

If your AWS profiles have other names, change each `personal-management`, `personal-dev` and `personal-prd` in `infra/stacks/`.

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

## Build everything

1. Run the bootstrap command:

   ```bash
   splat bootstrap
   ```

   The command runs `init` and `apply` on the `shared`, `workload` and `factory` stacks, in that order. For the reason, see [Terraform stacks](design/terraform-stacks.md).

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

To print the `kubectl` command again, run `splat factory output -raw kubeconfig_command`.

## Add prod

The bootstrap builds only the dev environment. The factory registers only the environments in the `workload_envs` local in `infra/stacks/factory/variables.tf`. Its first value is `["dev"]`.

1. Build the prod workload stack:

   ```bash
   splat -e prd workload apply
   ```

2. Add `"prd"` to `workload_envs` in `infra/stacks/factory/variables.tf`.
3. Apply the factory stack again:

   ```bash
   splat factory apply
   ```

## Daily use

`splat` uses the same commands as the Terraform CLI:

```
splat [-e <env>] <target> <terraform command> [terraform args...]
```

- Targets: `shared`, `factory` and `workload`. Each target is one stack.
- Commands: any Terraform command, for example `init`, `plan`, `show`, `apply`, `output` or `destroy`. `diff` is an alias for `plan`. `splat` sends all the arguments after the command to Terraform with no change.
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

2. Destroy the dev workload stack:

   ```bash
   splat workload destroy
   ```

3. If you added prod, destroy the prod workload stack:

   ```bash
   splat -e prd workload destroy
   ```

To build the stacks again:

1. If you added prod and want to keep it, build the prod workload stack first:

   ```bash
   splat -e prd workload apply
   ```

   `splat bootstrap` builds only the dev workload stack. The factory reads the state of each environment in `workload_envs`, so the prod state must exist.

2. If you added prod and do not want it now, delete `"prd"` from `workload_envs` in `infra/stacks/factory/variables.tf`.

3. Run `splat bootstrap`.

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

4. Delete all images from the ECR registry. In the Amazon ECR console of the factory account, open the `splat-factory-artifacts-registry` repository, select all images and delete them.

   The ECR registry has no `force_delete` setting, so Terraform cannot destroy it while it holds images.

WARNING: The next step destroys the ECR registry, and the `splat.tkpham.com` zone with all its DNS records. You cannot undo this step.

5. Destroy the shared stack:

   ```bash
   splat shared destroy
   ```
