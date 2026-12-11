<p align="center">
  <img src="docs/assets/logo.svg" width="120" alt="Splat logo">
</p>

<h1 align="center">Splat</h1>

<p align="center"><b>S</b>elf-service develo<b>p</b>er p<b>lat</b>form</p>

<p align="center">
  Splat is a self-service developer platform that removes DevOps bottlenecks and lets application teams ship their apps to production quickly and easily.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/Terraform-7B42BC?logo=terraform&logoColor=white" alt="Terraform">
  <img src="https://img.shields.io/badge/Kubernetes-326CE5?logo=kubernetes&logoColor=white" alt="Kubernetes">
  <img src="https://img.shields.io/badge/AWS-232F3E?logo=amazonwebservices&logoColor=white" alt="AWS">
</p>

## Key Capabilities

- **Pull request previews:** each labelled pull request gets its own copy of the app at a stable URL with TLS, deleted when the pull request closes.
- **Promotion:** CI builds each merge once, Kargo deploys the same image to dev, and production after an approval (partly built).
- **Secure supply chain:** images are scanned and signed in CI, and the clusters run only images signed by the platform.
- **No long-lived keys:** CI and cluster add-ons sign in to AWS through OIDC and IAM roles.
- **Tenant isolation:** each app runs in its own namespace with quotas and default-deny network policies.
- **Everything as code:** Terraform builds the AWS accounts and clusters, and Argo CD installs the add-ons from a GitOps repository.

## Architecture

[![Splat architecture](docs/assets/splat-architecture.drawio.png)](docs/assets/splat-architecture.drawio.png)

Click the diagram to open it at full size.

1. The `splat` CLI runs Terraform on your laptop. It builds the AWS side of the platform and installs Argo CD on the factory cluster.
2. A developer pushes code to an app repo. Each component of the app is a folder with a `Dockerfile` and a `splat.yaml` file.
3. A pull request or a merge starts the CI pipeline. It builds the image and stops if Trivy finds a critical vulnerability that has a fix.
4. CI pushes the image to Amazon ECR, and Cosign signs it.
5. Kargo sees the new image that a merge to `main` built.
6. Kargo commits the release to the GitOps repo: to dev at once, and to prod after an approval.
7. Argo CD reads the GitOps repo, and the pull requests that have the `preview` label.
8. Argo CD deploys the apps to the dev and prod clusters, and a preview of each labelled pull request to dev. Kyverno lets only signed images run.
9. End users open an app: Route 53 gives the address of the load balancer, and Envoy Gateway sends the request to the app.
10. Grafana Alloy sends the metrics, logs and traces of each cluster to Grafana Cloud.

## Getting Started

- To build the platform in your own AWS accounts, see [Build the platform](docs/build-the-platform.md).
- To ship an app on the platform, see [Onboard an app](docs/onboard-an-app.md).

## Documentation

- [Architecture](docs/architecture.md)
- [Previews](docs/preview-environments.md)
- [Terraform stacks](docs/design/terraform-stacks.md)

## License

[MIT](LICENSE)
