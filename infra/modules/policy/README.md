# Policy

This module defines the AWS resources that the cluster's policy engine, [Kyverno](https://kyverno.io), needs.

## Admission Controller Role

An IAM role for the Kyverno admission controller's service account (IRSA). Only the `kyverno-admission-controller` service account in the `kyverno` namespace can assume it.

> [!NOTE]
> The role can read images from the platform ECR repository. Kyverno needs this to verify image signatures: before a pod is created in a tenant namespace, Kyverno fetches the Cosign signature of each app image from ECR and denies the pod if the image is not signed by the platform's build workflow. This practice ensures that only images built by the platform can run, which blocks malicious or tampered images.
