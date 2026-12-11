# Previews

A preview is a running copy of a pull request. Any pull request with the `preview` label gets one. This page explains how the platform makes a preview, and how it deletes the preview.

## What happens when you open a pull request

The table shows the five steps from the label to the preview page.

| # | Who acts | What it sees | What it makes |
| --- | --- | --- | --- |
| 1 | ArgoCD ApplicationSet controller | A pull request with the `preview` label, in any repo of the organization. It reads GitHub every 60 seconds. | One `Application` for each `splat.yaml` file at the latest commit of the pull request. |
| 2 | ArgoCD application controller | The new `Application` | The `preview-<repo>-<number>` namespace, and a Deployment and a Service for the image of the pull request. If `expose` is `true`, also an `Ingress`. |
| 3 | ingress-nginx | An `Ingress` with `ingressClassName: nginx` | A routing rule on the shared load balancer. It writes the address of the load balancer into the `status` of the Ingress. |
| 4 | external-dns | That `status` address | An `A` record for `pr-<number>-<name>-<repo>.preview.splat.tkpham.com` in Route53. |
| 5 | Your browser | The DNS name resolves, and ingress-nginx terminates TLS | The preview page. |

<!-- TODO(owner): the old README said "roughly 60-90 seconds from label to page". The code cannot confirm it. Add it back if you measured it. -->

## Why the steps occur in this order

Each controller in steps 1 to 4 watches for one kind of input, and acts when that input appears. The input of each step is the result of the step before it. Thus step 4 cannot occur before step 3. external-dns needs an address for the record, and only ingress-nginx can supply that address.

## One certificate for all previews

The platform does not make a certificate for each pull request. cert-manager gets one wildcard certificate for `*.preview.splat.tkpham.com` from Let's Encrypt, one time. ingress-nginx uses it as its default certificate. All previews use the same certificate, so a pull request does not wait for a new certificate.

## What happens when the pull request closes

1. The ApplicationSet deletes the `Application` of each component.
2. The ArgoCD finalizer deletes the Deployment, the Service and the Ingress.
3. external-dns deletes the DNS record. It runs with `policy: sync` on its own `splat.tkpham.com` zone, so it has permission to delete records.
4. The `delete-preview-image.yaml` workflow in the app repo deletes the images of the pull request from the ECR registry.

The namespace stays. See [Known limits](#known-limits).

## Platform parts

The table shows the platform parts in the order that they act.

| Part | Where it runs | What it does |
| --- | --- | --- |
| `splat.yaml` file | App repo | Each folder with this file and a `Dockerfile` is one component. The file sets the name, the port and the size. |
| Pull request label | GitHub | A developer adds the `preview` label. The label starts the workflow. |
| Build workflow | GitHub Actions | The workflow builds the container image. Then the workflow sends the image to the ECR registry. |
| ECR registry | Factory account | The registry keeps the image. The image tag contains the repo name, the pull request number, the component name and the commit. |
| ApplicationSet | Factory cluster | The ApplicationSet reads GitHub every 60 seconds. It makes one Application for each component of each pull request that has the label. |
| Application controller | Factory cluster | The controller reads the Application. Then the controller applies the manifests to the workload cluster. |
| ArgoCD deploy role | Workload account | The role lets the controller use the API of the workload cluster. |
| `app` chart | GitOps repo | The chart runs the image of each pull request. It makes the Deployment, the Service and the Ingress. Dev uses the same chart with different values. |
| ingress-nginx | Workload cluster | The controller reads the Ingress. Then the controller sends the traffic to the app. |
| Load balancer | Workload account | The load balancer receives the traffic from the internet. ingress-nginx writes the address of the load balancer into the Ingress. |
| external-dns | Workload cluster | external-dns reads the address from the Ingress. Then external-dns writes a DNS record. |
| Preview DNS zone | Factory account | The zone keeps the records of all previews. The workload account uses a role to write into this zone. |
| cert-manager | Workload cluster | cert-manager gets one wildcard certificate from Let's Encrypt. All previews use this certificate. |
| ClusterIssuer | Workload cluster | The ClusterIssuer tells cert-manager which server to use. It also gives the DNS zone for the challenge. |
| IRSA roles | Both accounts | The roles give AWS permissions to each controller. Each controller gets only the permissions that it needs. |

The flow also needs the ECR registry policy, which lets the workload nodes read the image. It also needs the EKS access entry, which lets the application controller use the cluster API.

## Known limits

- The ApplicationSet sends all previews to one fixed cluster, `workload-cluster-dev`. The cluster name is in the ApplicationSet code.
- ArgoCD does not delete the preview namespace when the pull request closes. Each closed pull request leaves an empty namespace.
