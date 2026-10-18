# Foundation

This module defines prerequisite AWS resources used by our EKS cluster.

## VPC

We obviously need a VPC to put our EKS cluster in.

## VPC Subnets

The module uses CIDR blocks to maximise the number of available hosts, while reserving just enough network addresses. By default, the VPC CIDR block (/16) is divided into 8 sub-networks (/19). Noticeably, we will reserve only a small number of public hosts compared to the number for private hosts because we predict that most pods will be private.

### Public

Public subnets are used to place public nodes in. These nodes are then used to schedule pods that should be publicly available, such as LoadBalancer-type services. By default, there are two public sub-networks, `10.0.0.0/24` and `10.0.1.0/24`, equivalent to 254 hosts each.

### Private

Private subnets are used to place private nodes in. These nodes are then used to schedule pods that should be private, such as application pods. By default, there are two private sub-networks, `10.0.32.0/19` and `10.0.64.0/19`, equivalent to 8190 hosts each.

## Internet Gateway

An internet gateway is needed to make a "public" subnet public.

## NAT Instance & Elastic IP address

A NAT instance and an associated elastic IP address are needed in each public subnet to route traffic from the corresponding private subnets to the Internet.

## Route Tables

We need these to route traffic correctly.

## EKS Cluster Role

This role is used by the EKS control plane to interact with other AWS resources.
