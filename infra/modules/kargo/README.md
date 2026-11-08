# kargo

Prerequisites for Kargo on the factory cluster. Argo CD installs Kargo itself from the
GitOps repository (`factory/kargo.yaml`); this module creates what must not live in Git:

- the `kargo` namespace and the `kargo-api` Secret holding the admin password hash and token signing key
- the `kargo-shared-resources` namespace and a `github` git credential every Project can use to clone app repos and push promotions
- an IRSA role for the `kargo-controller` service account with read access to the platform ECR repository

Get the admin password with `ssdp factory output -raw kargo_admin_password`.
