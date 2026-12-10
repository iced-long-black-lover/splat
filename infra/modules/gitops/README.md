# GitOps

This module installs the platform's GitOps engine, [Argo CD](https://argo-cd.readthedocs.io), on the factory cluster, and connects it to the GitOps repository and to the clusters it deploys into.

## Argo CD

Installs Argo CD with its Helm chart. The Argo CD server is exposed through a `LoadBalancer` service.

## Root Application

The app-of-apps root: a single Application named `platform` that syncs every manifest in the GitOps repository, recursively. It skips the folders that are not manifests to apply directly:

- `charts/`, which holds Helm charts
- `envs/`, which holds the Helm values that Kargo writes
- `environments/`, which holds the add-on Helm values

Sync is automated with pruning, which deletes objects removed from the repository, and self-healing, which reverts manual changes made in the cluster. The Application uses the `default` project. Use a dedicated project to restrict what it can deploy.

## GitHub Credentials

Two secrets hold the same GitHub token in the formats different consumers need:

- `github-pat-basic-auth-format` is a `repo-creds` secret with a username and password. Argo CD uses it to clone every repository under `git_credentials_url`.
- `github-pat` holds the token alone, under the `token` key, for consumers that call the GitHub API, such as ApplicationSet generators.

## IRSA

An IAM role for the Argo CD application controller and server (IRSA). The controller uses it to deploy to the other clusters, and the server uses it to show their resources in the UI.

## Managed Clusters

The IRSA role can assume the deploy role of each cluster in `managed_clusters`. The cluster module creates that deploy role in each cluster's account and gives it access to the Kubernetes API.

Each managed cluster is registered with Argo CD as a [cluster secret](https://argo-cd.readthedocs.io/en/stable/operator-manual/declarative-setup/#clusters) that uses the deploy role to connect, as the [Argo CD EKS guide](https://argo-cd.readthedocs.io/en/stable/operator-manual/declarative-setup/#eks) describes. The secret also carries the cluster's labels and annotations, so ApplicationSets can select the cluster and read its settings.

The factory cluster itself is registered the same way, with its own labels and annotations, so ApplicationSets can select it too.
