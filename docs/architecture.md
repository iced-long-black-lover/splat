# Architecture

The platform uses two kinds of AWS account. The factory account builds the images and deploys them. Each environment has a workload account, which runs the apps. Three kinds of repo hold the code: one repo for the AWS resources, one repo for the cluster state, and the app repos.

## Factory and workload accounts

```
                          Factory account
        +----------------------------------------------+
        |  EKS "factory" cluster                       |
        |    argocd  - watches GitHub, owns delivery   |
        |    kargo   - promotes dev to prod (planned)  |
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

The factory runs ArgoCD and Kargo, and holds the ECR registry. The workload accounts run the apps, one account for each environment. The dev environment exists now. The prod environment is optional. See [Add prod](build-the-platform.md#add-prod).

ArgoCD runs one time, in the factory. It reaches each workload cluster through the ArgoCD deploy role, an IAM role in the workload account, and an EKS access entry. The workload nodes pull images from the ECR registry through a registry policy.

The prod cluster API is private. Operators reach it through a bastion that accepts only AWS Systems Manager (SSM) sessions.

Kargo will promote the image of each `main` build from dev to prod. The dev stage is not complete yet, so no promotion runs now.

## Three kinds of repo

| Repo | Holds |
| --- | --- |
| self-service-developer-platform (this repo) | The Terraform that builds the AWS resources of the platform and installs ArgoCD. |
| [self-service-developer-platform-gitops](https://github.com/iced-long-black-lover/self-service-developer-platform-gitops) | The state of the clusters: the add-ons, the ApplicationSet for previews and the Helm charts. |
| [self-service-developer-platform-app-1](https://github.com/iced-long-black-lover/self-service-developer-platform-app-1), [self-service-developer-platform-app-2](https://github.com/iced-long-black-lover/self-service-developer-platform-app-2) | Example apps. Each app follows the contract: a `Dockerfile` and an `ssdp.yaml` file. |

ArgoCD syncs the GitOps repo. A change merged to `main` in that repo gets to the clusters without a Terraform run.

## What this repo holds

```
infra/
  stacks/
    shared/               # ECR, GitHub Actions role, preview DNS zone, cross-account DNS role
    factory/              # network, EKS cluster, ArgoCD, Kargo, root app, workload cluster registration
    workload/dev/         # network, EKS cluster with the ArgoCD deploy role, preview add-on roles
    workload/prd/         # network with its own CIDRs, private EKS cluster, bastion - no previews
  modules/
    network/              # VPC, public and private subnets, NAT instances and S3 endpoint
    bastion/              # SSM-only bastion for reaching a private cluster API
    node-autoscaling/     # Karpenter controller role, interruption queue and event rules
    gitops/               # ArgoCD, root app, GitHub credentials, IRSA role, managed cluster registration
    promotion/            # Kargo namespace, admin secret, git credential and controller IRSA role
    cluster/              # cluster and its control plane role, node group, OIDC provider, admin role, optional ArgoCD deploy role
    dns/                  # IRSA roles that let external-dns and cert-manager change DNS records
    policy/               # IRSA role that lets Kyverno read image signatures from ECR
    secrets/              # IRSA role that lets External Secrets Operator read Secrets Manager
  ssdp.sh                 # Terraform wrapper that runs stacks in order and picks the environment
docs/                     # guides and design docs
docs/assets/              # architecture diagrams (draw.io)
```

For more detail on some modules, read their READMEs:

- [network](../infra/modules/network/README.md)
- [cluster](../infra/modules/cluster/README.md)
- [dns](../infra/modules/dns/README.md)
- [gitops](../infra/modules/gitops/README.md)
- [bastion](../infra/modules/bastion/README.md)
- [node-autoscaling](../infra/modules/node-autoscaling/README.md)
- [policy](../infra/modules/policy/README.md)
- [secrets](../infra/modules/secrets/README.md)
- [promotion](../infra/modules/promotion/README.md)
