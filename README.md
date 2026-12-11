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

<p align="center">
  <img src="docs/assets/splat-architecture.drawio.svg" alt="Splat target architecture">
</p>

## Getting Started

- To build the platform in your own AWS accounts, see [Build the platform](docs/build-the-platform.md).
- To ship an app on the platform, see [Onboard an app](docs/onboard-an-app.md).

## Documentation

- [Architecture](docs/architecture.md)
- [Previews](docs/preview-environments.md)
- [Terraform stacks](docs/design/terraform-stacks.md)

## License

[MIT](LICENSE)
