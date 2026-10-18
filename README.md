# Self-Service AWS Developer Platform

A self-service platform that lets product teams build and ship production-grade
applications without needing to know the company's underlying infrastructure, standards
or policies. It aims to take the pain out of application deployment in mid-to-large companies.

## Contents

- [Genesis](#genesis)
- [Objectives](#objectives)
- [How to achieve objectives](#how-to-achieve-objectives)
- [Features](#features)
- [How it works](#how-it-works)
  - [Factory and workload](#factory-and-workload)
  - [Preview environments](#preview-environments)
    - [What happens when you open a pull request](#what-happens-when-you-open-a-pull-request)
    - [Components](#components)
- [Design choices](#design-choices)
  - [Split the Terraform stacks by cost to minimize operational overhead](#split-the-terraform-stacks-by-cost-to-minimize-operational-overhead)
- [Repository layout](#repository-layout)
- [Getting started](#getting-started)

## Genesis

Truth be told, application teams don't want to deal with, or even know about, all the
infrastructure it takes to deploy their apps. They just want to follow a simple guide or
contract that works like magic. Deployment hurts even more in bigger companies, where
there are simply too many policies and standards to keep track of.

Infra teams aren't any happier. They don't want to be on call, or get pinged all the time
to provision resources for app teams. And the picture is getting worse in the age of AI, that
apps ship so frequently that infra teams have become the bottleneck.

So I propose that infra teams build and run a self-service platform instead. Such a platform
abstracts away the infrastructure configuration, so app teams can focus on the stuff that
truly matters.

## Objectives

1. **Self-Service Onboarding**

   Onboarding a new project (repository) needs no changes to the platform. The platform
   picks up any project that follows its conventions automatically.

2. **Safe Collaboration**

   Multiple teams can work on different projects in the same cluster without affecting
   each other.

3. **Native Trunk-Based Development (TBD) Support**

   The platform is built around trunk-based development: every change merged to `main` is
   built once, and that same build is promoted through DEV, QAS and PRD.

4. **Production-Grade Prod Cluster**

   The Kubernetes cluster in the prod account meets production-grade standards for high
   availability, resilience, security and access control, observability, and disaster
   recovery.

5. **Easy Reconstruction**

   The platform team can rebuild the whole platform from Infrastructure as Code (IaC),
   with no manual steps.

6. **Cost Efficiency**

   The platform keeps running costs low, for example by paying for expensive resources
   only while they are in use.

## How to achieve objectives

1. **Self-service onboarding.** App teams ship without filing infra tickets:
   - A repo joins the platform by following one documented contract: a `Dockerfile` and a `deploy/` directory.
   - Onboarding a new repo needs no change in the platform repository.
   - App teams never handle AWS credentials, clusters or DNS directly.
2. **Multiple teams share the same cluster safely:**
   - Each application gets its own namespace in every environment.
   - Every namespace has a resource quota and default limits, so no app can starve the others. Only the platform team can raise them.
   - Namespaces are isolated by default (network, access and secrets). Only the platform team can open traffic between them.
3. **Native support for trunk-based development (TBD):**
   - Every pull request labelled `preview` gets its own live environment at a stable URL, running the image built from that PR, and removed when the PR closes.
   - Every merge to `main` is built once and deployed to DEV automatically.
   - The exact image tested in DEV, identified by digest, is promoted to PRD by a manual approval.
4. **The production cluster is production grade:**
   - Nodes and the Kubernetes API are private; only load balancers face the internet.
   - It survives the loss of one availability zone.
   - Workloads get least-privilege AWS access through IRSA; no human uses cluster-admin day to day.
   - Critical resources are protected from accidental destroy.
5. **Secure by default:**
   - No long-lived AWS keys anywhere: CI and controllers authenticate through OIDC.
   - Clusters run only images from the platform's ECR, as non-root, with resource limits.
   - All public endpoints serve TLS with automatically renewed certificates.
6. **Platform is easily reconstructed with IaC**
   - Platform is 100% provisioned using IaC.
7. **Platform is as cheap as possible**

## Features

- **Live Preview**: application is automatically deployed when dev opens PR to merge to main, providing devs with live preview for quick validation.
- **Multi-env Deployment**: application is deployed and promoted to DEV/QAS/PRD envs.

## Architecture

### Factory and workload

```
                    Management / factory account
        +----------------------------------------------+
        |  EKS "factory" cluster                       |
        |    argocd  - watches GitHub, owns delivery   |
        |  ECR       - images for every account        |
        +---------------+------------------+-----------+
                        |                  |
              assume role + EKS access entry
                        |                  |
              +---------v----+      +------v-------+
              | dev account  |      | prd account  |
              |   EKS        |      |   EKS        |
              +--------------+      +--------------+
```

The **factory** is the control plane - it runs ArgoCD and holds the container registry.
**Workload** accounts are where applications actually run, one per environment.

ArgoCD is deployed once in the factory, and reaches into workload clusters over a
cross-account IAM role plus an EKS access entry.

### Preview environments

An ArgoCD `ApplicationSet` with a pull request generator polls GitHub for open PRs
carrying the `preview` label. Each one produces its own `Application`, namespace and
deployment, pinned to that PR's commit. A resource finalizer guarantees the whole
environment is removed when the PR closes.

#### What happens when you open a pull request

Nobody is watching for your PR. Five controllers each react to something the previous
one created, and the URL appears at the end of the chain. Roughly 60-90 seconds from
label to loadable page.

| #   | Who acts                         | What it sees                                               | What it creates                                                                                           |
| --- | -------------------------------- | ---------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| 1   | ArgoCD ApplicationSet controller | A PR labelled `preview`, found by polling GitHub every 60s | An `Application` for that PR                                                                              |
| 2   | ArgoCD application controller    | The new `Application`                                      | The `preview-<repo>-<number>` namespace, and the app's `deploy/` manifests plus an `Ingress`              |
| 3   | ingress-nginx                    | An `Ingress` with `ingressClassName: nginx`                | A routing rule on the shared load balancer, and the LB's address written back into the Ingress's `status` |
| 4   | external-dns                     | That `status` address                                      | An `A` record for `pr-<number>.preview.tkpham.com` in Route53                                             |
| 5   | Your browser                     | DNS resolves, TLS terminates at nginx                      | The preview page                                                                                          |

Two things worth understanding, because they are where the surprises live:

**Nothing is pushed - everything is a reaction.** Each controller watches the cluster
and acts when it sees something it recognises. That is why step 4 cannot happen before
step 3: external-dns needs an address to point the record at, and only the ingress
controller can supply one.

**Certificates are not created per PR.** A single wildcard certificate for
`*.preview.tkpham.com` is issued once by cert-manager and handed to nginx as its default.
Every preview reuses it, so no PR waits on certificate issuance.

When the PR closes, the ApplicationSet deletes the `Application`, its finalizer tears
down the namespace, and external-dns removes the DNS record - it runs `policy: sync`
against a dedicated `preview.tkpham.com` zone, so it is allowed to delete.

#### Components

The preview URL needs many components. Each component does one task. The table
shows the components in the order that they do their tasks.

| Component               | Where it runs          | What it does                                                                                                                      |
| ----------------------- | ---------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| Pull request label      | GitHub                 | A developer adds the `preview` label. The label starts the workflow.                                                              |
| Build workflow          | GitHub Actions         | The workflow builds the container image. Then the workflow sends the image to ECR.                                                |
| ECR registry            | Factory account        | The registry keeps the image. The image tag contains the repository name, the pull request number, and the commit.                |
| ApplicationSet          | Factory cluster        | The ApplicationSet reads GitHub every 60 seconds. It makes one Application for each pull request that has the label.              |
| Application controller  | Factory cluster        | The controller reads the Application. Then the controller applies the manifests to the workload cluster.                          |
| Cross-account role      | Workload account       | The role lets the controller use the API of the workload cluster.                                                                 |
| `deploy/` directory     | Application repository | The directory holds the manifests of the application.                                                                             |
| `preview-ingress` chart | Platform repository    | The chart makes one Ingress for each pull request.                                                                                |
| ingress-nginx           | Workload cluster       | The controller reads the Ingress. Then the controller sends the traffic to the application.                                       |
| Load balancer           | Workload account       | The load balancer receives the traffic from the internet. ingress-nginx writes the address of the load balancer into the Ingress. |
| external-dns            | Workload cluster       | external-dns reads the address from the Ingress. Then external-dns writes a DNS record.                                           |
| Preview DNS zone        | Factory account        | The zone keeps the records of all previews. The workload account uses a role to write into this zone.                             |
| cert-manager            | Workload cluster       | cert-manager gets one wildcard certificate from Let's Encrypt. All previews use this certificate.                                 |
| ClusterIssuer           | Workload cluster       | The ClusterIssuer tells cert-manager which server to use. It also gives the DNS zone for the challenge.                           |
| IRSA roles              | Both accounts          | The roles give AWS permissions to each controller. Each controller gets only the permissions that it needs.                       |

Two components do no work in this flow, but the flow stops without them. The ECR
registry policy lets the workload nodes read the image. The access entry lets the
application controller use the cluster API.

## Design choices

### Split the Terraform stacks by cost to minimize operational overhead

| Stack        | Holds                                                                             | Lifecycle                       |
| ------------ | --------------------------------------------------------------------------------- | ------------------------------- |
| `persistent` | Cheap or free resources like VPC, subnets, IAM roles, ECR, the preview DNS zone   | long-lived, near-zero cost      |
| `ephemeral`  | Hourly-based cost like EKS control plane, node groups, ArgoCD and cluster add-ons | destroyed and rebuilt on demand |

The two halves are joined through remote state outputs, so the expensive half can be torn
down at the end of a session and rebuilt when needed against the same network and the
same identities.

## Repository layout

```
infra/
  stacks/
    factory/persistent    # VPC, EKS cluster role, shared ECR, GitHub Actions role,
                          # preview DNS zone, cross-account DNS role
    factory/ephemeral     # EKS cluster, node group, ArgoCD, root app, workload cluster registration
    workload/dev/
      persistent          # VPC, EKS cluster role, ArgoCD cross-account deploy role
      ephemeral           # EKS cluster, plus the preview environment
    workload/prd/
      persistent          # same foundation as dev, plus private subnets and NAT for the nodes
      ephemeral           # EKS cluster only - prod gets no previews
  modules/
    workload-foundation/  # network, cluster role and deploy role shared by every environment
    eks-cluster/          # cluster, node group, OIDC provider, ArgoCD access entry
    preview-environment/  # ingress-nginx, cert-manager, wildcard certificate, external-dns
  charts/
    root-app/             # ArgoCD app-of-apps that syncs gitops/
    cert-issuer/          # Let's Encrypt ClusterIssuer solving DNS-01 through Route53
    preview-certificate/  # wildcard certificate ingress-nginx serves for every preview
    preview-ingress/      # one Ingress per preview, rendered by the pr-preview ApplicationSet
  ssdp.sh                 # Terraform wrapper that runs stacks in order and picks the environment
gitops/
  applications/           # ArgoCD ApplicationSet that creates PR previews
app/                      # earlier sample app, superseded by the test-app repository
docs/assets/              # architecture diagrams (draw.io)
```

## Getting started

Requires Terraform 1.15+, the AWS CLI, and these AWS profiles:

| Profile               | Account                                                |
| --------------------- | ------------------------------------------------------ |
| `personal-management` | Factory, and the S3 bucket holding all Terraform state |
| `personal-dev`        | Dev workload                                           |
| `personal-prd`        | Prod workload                                          |

Each workload environment has its own stacks under `infra/stacks/workload/<env>/`, with
its own state file. The stacks share their resources through `infra/modules/`, so dev and
prod differ only where their configuration says so. Each stack also pins its AWS account,
so a profile pointing at the wrong account fails before anything changes.

### Apply order

The stacks read each other's outputs through remote state, so they must be applied in
this order:

1. `factory/persistent` and `workload/persistent` - in either order
2. `workload/ephemeral` - reads the preview zone and DNS role from `factory/persistent`
3. `factory/ephemeral` - reads the workload cluster endpoints and deploy roles to register
   them with ArgoCD

The factory registers only the environments listed in `workload_envs` in
`infra/stacks/factory/ephemeral/variables.tf`, which starts as `dev`. To add prod, apply
its stacks with `ssdp -e prd workload apply`, add `"prd"` to that list, then apply
`factory/ephemeral` again.

### Install ssdp

`infra/ssdp.sh` wraps Terraform for these stacks. Link it onto your `PATH` as `ssdp` once,
from the repository root, so you can run `ssdp` from any directory:

```bash
mkdir -p ~/.local/bin
ln -sf "$PWD/infra/ssdp.sh" ~/.local/bin/ssdp   # ~/.local/bin must be on your PATH
```

Or add an alias to your shell profile instead:

```bash
echo "alias ssdp=\"$PWD/infra/ssdp.sh\"" >> ~/.zshrc
```

Then build everything in the order above with one command:

```bash
ssdp bootstrap          # init and apply all four stacks; prompts for git_pat
```

`git_pat` is a GitHub token ArgoCD uses to read repositories and pull requests.

### Day-to-day use

`ssdp` mirrors the Terraform CLI, so there is no new contract to learn:

```
ssdp [-e <env>] <target> <terraform command> [terraform args...]
```

- **Targets:** `factory` and `workload` cover both layers, persistent then ephemeral.
  `factory/persistent`, `factory/ephemeral`, `workload/persistent` and
  `workload/ephemeral` cover one stack.
- **Commands:** any Terraform command (`init`, `plan`, `show`, `apply`, `output`,
  `destroy`, ...). `diff` is an alias for `plan`. Everything after the command is passed
  to Terraform unchanged.
- **Environment:** `-e <env>` (or `SSDP_ENV`) picks which `stacks/workload/<env>/`
  directory the workload targets run in. It defaults to `dev`.

```bash
ssdp factory plan
ssdp workload/ephemeral apply -auto-approve
ssdp -e prd workload/persistent show
ssdp factory/ephemeral output -raw kubeconfig_command   # point kubectl at the factory
```

To save cost, destroy the ephemeral stacks and keep the persistent ones:

```bash
ssdp factory/ephemeral destroy
ssdp workload/ephemeral destroy
```

Destroying a two-layer target (`ssdp factory destroy`) tears down the ephemeral layer
first.

### Known gaps

- **Previews only support the test app.** The ApplicationSet hardcodes the service name
  (`test-app`), the port (`80`) and the target cluster (`workload-cluster-dev`).
