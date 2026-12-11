# Promotion

This module prepares the factory cluster for the platform's promotion engine, [Kargo](https://docs.kargo.io), which promotes app releases from one environment to the next. Argo CD installs Kargo itself from the GitOps repository.

## Admin Account

The `kargo` namespace and the `kargo-api` secret, which holds the admin password hash and the token signing key. The Kargo Helm chart reads this secret through `api.secret.name`. Terraform generates both values.

> [!NOTE]
> Get the admin password with `terraform -chdir=infra/stacks/factory output -raw kargo_admin_password`.

## Git Credentials

Kargo uses the `github` git credential to clone app repositories and to push promotions to the GitOps repository. It works for every repository under `git_credentials_url`.

The credential is in the `kargo-shared-resources` namespace, so every Kargo Project can use it. See [Managing Secrets](https://docs.kargo.io/operator-guide/security/managing-secrets). Terraform creates this namespace, so Kargo must be told not to create it to avoid ops conflicts.

## Controller Role

An IAM role for the `kargo-controller` service account (IRSA), with read-only access to the platform's ECR repository, so Kargo can discover new app images. This role is shared by all Projects.

> [!NOTE]
> By default, Kargo first tries to assume a role named `kargo-project-<project>` for each Project. See [Ambient Credentials](https://docs.kargo.io/operator-guide/security/ambient-credentials). This module does not create those roles, so Kargo falls back to this role.
