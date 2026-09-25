# Self-Service AWS Developer Platform

An internal developer platform for mid-to-large engineering teams. It lets product teams
build and ship production-grade applications without needing to know the underlying
infrastructure, the CI/CD practices or the company security policies.

## Contents

- [The problem](#the-problem)
- [What the platform offers](#what-the-platform-offers)
- [How it works](#how-it-works)
  - [Factory and workload](#factory-and-workload)
  - [Preview environments](#preview-environments)
- [Design choices](#design-choices)
  - [Split the Terraform stacks by cost to minimize operational overhead](#split-the-terraform-stacks-by-cost-to-minimize-operational-overhead)
- [Repository layout](#repository-layout)
- [Getting started](#getting-started)

## The problem

Deployment frequency keeps climbing. AI-assisted development means more changes landing
more often, from more teams at once.

When every one of those deploys needs the platform team in the loop, that team becomes
two things it should never be: a queue, and a single point of failure. Adding headcount
does not fix it, because the bottleneck is the coupling, not the capacity.

The fix is to remove the coupling. The platform team builds and operates an internal
platform once, and product teams use it to ship on their own.

## What the platform offers

- **A live preview URL on every pull request** - validate a change in a fully isolated
  environment before it reaches any workload account. It is cleaned up automatically when
  the PR is merged or closed.
- **Deploy by merging** - No tickets, no handoffs, no platform engineer on the critical path.
- **Hard isolation between environments** - Each environment is its own AWS account, so a
  mistake in dev cannot reach production.

## How it works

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

## Design choices

### Split the Terraform stacks by cost to minimize operational overhead

| Stack        | Holds                                                         | Lifecycle                       |
| ------------ | ------------------------------------------------------------- | ------------------------------- |
| `persistent` | Cheap or free resources like VPC, subnets, IAM roles, ECR     | long-lived, near-zero cost      |
| `ephemeral`  | Hourly-based cost like EKS control plane, node groups, ArgoCD | destroyed and rebuilt on demand |

The two halves are joined through remote state outputs, so the expensive half can be torn
down at the end of a session and rebuilt when needed against the same network and the
same identities.

## Repository layout

```
infra/
  factory/persistent    # VPC, EKS cluster role, shared ECR
  factory/ephemeral     # EKS cluster, node group, ArgoCD install
  workload/persistent   # per-account VPC, IAM, cross-account deploy role
  workload/ephemeral    # per-account EKS cluster and node group
  tf.sh                 # wrapper that targets the right account and workspace
gitops/
  applications/         # ArgoCD Application and ApplicationSet manifests
app/                    # sample application used to exercise preview environments
docs/assets/            # architecture diagrams (draw.io)
```

## Getting started

Requires Terraform 1.15+, the AWS CLI, and a profile per account.

```bash
cd infra

./tf.sh init              # initialise both factory stacks
./tf.sh up                # build the factory: network, cluster, ArgoCD
./tf.sh workload-up dev   # build the dev workload account

./tf.sh down              # destroy factory compute, keep the network
./tf.sh nuke              # destroy everything in the factory account
```

`up` prints the command to point `kubectl` at the freshly built cluster.
