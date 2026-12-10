# Foundation

This module defines the prerequisite network and the IAM configurations for an EKS cluster.

## VPC

The VPC is the private network that the cluster is deployed into.

> [!IMPORTANT]
> DNS support and DNS hostnames must be enabled for the control plane and the nodes to resolve each other.

## VPC Subnets

The two default zones are `ap-southeast-2a` and `ap-southeast-2b`. Each zone contains a private and a public subnet.

The private subnets offer a much larger pool of host IP addresses, because most nodes and pods are private. By default, the private and public subnets have 8187 (`/19`) and 251 (`/24`) usable host IP addresses respectively, as AWS reserves 5 addresses in every subnet.

### Public

Public subnets hold what must be reachable from the Internet: the internet-facing load balancers and the NAT instances. They carry the `kubernetes.io/role/elb` tag, so the AWS controllers know where to place internet-facing load balancers. By default, they are `10.0.0.0/24` and `10.0.1.0/24`.

### Private

Private subnets hold the worker nodes, the pods and the internal load balancers. They carry the `kubernetes.io/role/internal-elb` tag, so the AWS controllers know where to place internal load balancers. By default, they are `10.0.32.0/19` and `10.0.64.0/19`.

> [!IMPORTANT]
> Choose the CIDR block of each VPC carefully. Two VPCs can only be peered if their CIDR blocks do not overlap.

## Internet Gateway

An internet gateway is what makes a "public" subnet public. The public route table sends all Internet traffic to it.

## NAT Instance & Elastic IP address

**At least one** NAT instance is placed in each zone to allow pods in the private subnets to send outbound Internet traffic, for example to pull container images from AWS ECR or to call AWS APIs.

> [!NOTE]
> The module runs one [fck-nat](https://github.com/RaJiska/terraform-aws-fck-nat) instance in the public subnet of each zone, instead of a managed NAT gateway, purely to reduce cost while testing the platform. We recommend replacing it with a managed NAT gateway, or using **multiple** larger instances, to handle production traffic reliably and ensure high availability.

## Route Tables

Each subnet is associated with a route table that routes its traffic. The private route table IDs are an output, so a stack can add routes to a peered VPC. The factory uses them to reach the private API server of the prd cluster.

> [!TIP]
> Each route table has a route to an S3 gateway endpoint, so pods pull container image layers (ECR stores them in S3 under the hood) directly through the endpoint instead of through the NAT instances, which reduces cost.

## EKS Cluster Role

This role is used by the EKS control plane to interact with other AWS resources. It has the `AmazonEKSClusterPolicy` managed policy, and its ARN is passed to the cluster module.
