# Factory

This stack builds the factory cluster in the management account. The factory is the platform's control plane: it runs Argo CD, Kargo and Backstage, and deploys apps to the workload clusters. No app runs on it.

Apply it after the `shared` and `workload` stacks, because it reads their outputs. See [Terraform stacks](../../../docs/design/terraform-stacks.md).

## Remote State Dependencies

The stack reads IDs from the other stacks through `terraform_remote_state` instead of hardcoding them:

- from the `shared` stack: the ECR repository, the hosted zone and the factory's DNS role
- from each `workload` stack in `workload_envs`: the cluster's endpoint, CA, deploy role and add-on settings

A workload environment that has no cluster is skipped, so the factory can still be planned and destroyed after a workload stack is destroyed.

## Cluster

The factory runs a small, known set of tools, so it does not need node autoscaling. Hence, it uses a fixed node group of 2 nodes.

> [!NOTE]
> The cluster's API endpoint and CA change every time the cluster is rebuilt. Refresh your kubeconfig after each rebuild with the command in the `kubeconfig_command` output.

## Cluster Registration

Argo CD registers each cluster with labels, and configures its add-ons through annotations. See [How add-ons get their AWS settings](../../../docs/architecture.md#how-add-ons-get-their-aws-settings).

The workload clusters are registered as `workload-cluster-<env>`, because Argo CD needs a unique name for each cluster.

## Add-ons

The factory runs only the add-ons that the platform tools need: Kargo, Backstage, DNS and certificates, the gateway and External Secrets Operator. It does not run node autoscaling or the image signature policy, because no app runs on it.

## Peering to Production

Because the API server of the production cluster is private for better security, the factory VPC is peered with the production VPC. This lets Argo CD talk to the API server and deploy applications.
