# Secrets

This module defines the AWS resources that the cluster's secrets operator, [External Secrets Operator](https://external-secrets.io), needs to sync secrets from AWS Secrets Manager into Kubernetes Secrets.

## Controller Role

An IAM role for the External Secrets Operator's service account (IRSA). Only the `external-secrets` service account in the `external-secrets` namespace can assume it.

The role can only read secrets (`GetSecretValue` and `DescribeSecret`) whose names start with one of the prefixes in `secret_prefixes`, in the cluster's own account and region. Each stack passes its own prefixes, so a cluster cannot read the secrets of another environment:

| Stack | Secret prefixes |
| --- | --- |
| factory | `ssdp/factory/` |
| workload/dev | `ssdp/dev/`, `ssdp/preview/`, `ssdp/platform/` |
| workload/prd | `ssdp/prd/`, `ssdp/platform/` |

> [!NOTE]
> Name each secret `ssdp/<env>/<consumer>/<what>`, for example `ssdp/factory/backstage/github-app`, so it falls under the right prefix. The role has no `kms:Decrypt` permission, so the secrets must be encrypted with the default AWS managed key.
