# Promotion

This module prepares the factory cluster for the platform's promotion engine, [Kargo](https://docs.kargo.io), which promotes app releases from one environment to the next. Argo CD installs Kargo itself from the GitOps repository. This module creates what must not live in Git.

## Admin Account

The `kargo` namespace and the `kargo-api` secret, which holds the admin password hash and the token signing key. The Kargo Helm chart reads this secret through `api.secret.name`. Terraform generates both values.

> [!NOTE]
> Get the admin password with `ssdp factory output -raw kargo_admin_password`.

## Git Credentials

A `github` git credential in the `kargo-shared-resources` namespace, for every repository under `git_credentials_url`. Kargo uses it to clone app repositories and to push promotions to the GitOps repository. Because it is in the shared resources namespace, every Kargo Project can use it. See [Managing Secrets](https://docs.kargo.io/operator-guide/security/managing-secrets).

Terraform creates the shared resources namespace, so the Kargo chart must be told not to create it.

## Controller Role

An IAM role for the `kargo-controller` service account (IRSA), with read-only access to the platform's ECR repository, so Kargo can discover new app images.

All Projects share this role. Kargo first tries to assume a role named `kargo-project-<project>` for each Project, as [Ambient Credentials](https://docs.kargo.io/operator-guide/security/ambient-credentials) describes. This role cannot assume other roles, so that attempt fails and Kargo uses this role instead.
