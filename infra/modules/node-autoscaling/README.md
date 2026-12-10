# Node Autoscaling

This module defines the AWS resources that the cluster's node autoscaler, [Karpenter](https://karpenter.sh), needs to launch and remove worker nodes.

## Controller Role

An IAM role for the Karpenter controller's service account (IRSA). Only the `karpenter` service account in the `karpenter` namespace can assume it.

Every action that creates, changes or deletes a resource is limited to resources tagged for this cluster, so Karpenter cannot touch the nodes of another cluster. The permissions follow the [Karpenter controller policy](https://karpenter.sh/docs/reference/cloudformation/#controller-authorization), and each policy statement keeps the same `Sid` as the documentation, so you can look it up there.

## Interruption Queue

An SQS queue that receives events that warn a node is about to stop, such as a Spot interruption. Karpenter reads it and drains the node in time. Messages expire after 5 minutes because an older event is too late to act on. The queue is encrypted, and its policy lets EventBridge send messages and rejects any request that does not use TLS.

## Interruption Event Rules

One EventBridge rule per kind of event sends the events of this account and region to the queue. The [Karpenter documentation](https://karpenter.sh/docs/reference/cloudformation/#rules) describes each event.
