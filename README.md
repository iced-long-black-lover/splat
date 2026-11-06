# Self-Service AWS Developer Platform

<!-- TODO(owner): keep this title, or use the repo name "self-service-developer-platform"? -->

The Self-Service AWS Developer Platform lets app teams ship apps to AWS without touching infrastructure. A team adds a Dockerfile and an ssdp.yaml file to its repo, and the platform builds the app and runs a preview of each pull request on AWS. These two files are the contract between the app team and the platform.

In larger companies, the platform team often becomes the bottleneck, and app teams must learn policies that do not concern their work. With this platform, the platform team builds and runs the platform once, from code, and app teams serve themselves.

## Key Features

Features that are not built yet have the mark "(planned)".

<!-- TODO(owner): add basic observability (logs and metrics) as a planned feature, or leave it out? -->

Productivity

- The platform finds every repo in the GitHub organization that follows the contract. A new app needs no change to the platform.
- Each pull request with the preview label gets a running copy of the app at a stable URL.
- CI builds each merge to main one time. The platform will deploy that image to dev, and an approval will promote the same image to prod (planned).

Safe collaboration

- Each preview runs in its own Kubernetes namespace.
- Each preview namespace gets a resource quota and default limits, so one team cannot use the resources of another team.

Security

- CI signs in to AWS with GitHub OIDC, and cluster controllers use IAM roles for service accounts (IRSA). The platform stores no long-lived AWS keys.
- The prod cluster API is private. Operators reach it through a bastion that accepts only AWS Systems Manager (SSM) sessions.
- Every preview URL serves TLS with a certificate that renews automatically.

Reliability and operations

- One command builds the shared AWS resources, the dev environment and the cluster that deploys the apps, all from Terraform code.
- The clusters get their add-ons and settings from a separate Git repo. A change merged to that repo reaches the clusters without a Terraform run.
- Prod continues to operate when one availability zone fails (planned).

Cost

- When a pull request closes, the platform deletes the preview app and its images.
- You can destroy the clusters and keep the shared registry and DNS zone. While the platform is idle, you pay only for the stored images, the DNS zone and the Terraform state bucket.

## Getting Started

- To ship an app on the platform, set up the repo, add the two files and label a pull request. See [Onboard an app](docs/onboard-an-app.md).
- To build the platform in your own AWS accounts, change the account values in the code, install the ssdp command and run one bootstrap command. See [Build the platform](docs/build-the-platform.md).

## Documentation

These pages explain how the platform works and the reasons for its design.

<!-- TODO(owner): add design docs for prod connectivity, Kargo promotion, namespace isolation and cost when you supply the reasoning. -->

- [Architecture](docs/architecture.md): the AWS accounts of the platform, and the three kinds of repo that hold its code.
- [Previews](docs/preview-environments.md): how a labelled pull request becomes a live URL, and how the platform deletes it.
- [Terraform stacks](docs/design/terraform-stacks.md): why the Terraform code is split into three parts with separate state, and the order to apply them.
