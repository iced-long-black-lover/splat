# Bastion

This module defines a bastion host that lets developers reach the private EKS cluster's API server from their own machines. The production stack uses it because its cluster has no public endpoint.

## IAM Role

A role that the bastion instance assumes. It has:

- the `AmazonSSMManagedInstanceCore` managed policy, so the SSM agent on the instance can register with Session Manager
- `eks:DescribeCluster` on the cluster, so the bastion can build a kubeconfig for it

## Cluster Access

An EKS access entry gives the bastion role admin access to the Kubernetes API of the cluster.

## Security Group

Allows outbound traffic only, on all protocols, for SSM, the EKS API and package downloads. There is no inbound rule, because developers connect through SSM Session Manager instead of SSH.

## EC2 Instance

An Amazon Linux 2023 instance in a private subnet. It reaches SSM through the NAT instance, requires IMDSv2 and encrypts its root volume.

When the instance starts, its user data installs a `kubectl` that matches the cluster version and writes a shared kubeconfig for the cluster. Session Manager shells skip login profiles, so a `kubectl` wrapper points at that kubeconfig directly. A change to the user data replaces the instance.

> [!NOTE]
> To open a shell on the bastion, run the command in the `connect_command` output. Then use `kubectl` as usual.
