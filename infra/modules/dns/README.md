# DNS

This module defines the AWS identities that the cluster's DNS add-ons, [external-dns](https://kubernetes-sigs.github.io/external-dns/) and [cert-manager](https://cert-manager.io), need to change records in the platform's hosted zone.

- external-dns creates the DNS records for the cluster's gateways and services.
- cert-manager creates the TXT records that solve DNS-01 challenges, so it can issue TLS certificates.

## Controller Roles

One IAM role per add-on, for its service account (IRSA). Only the `external-dns` service account in the `external-dns` namespace, and the `cert-manager` service account in the `cert-manager` namespace, can assume them. These names must match the add-ons in the GitOps repository.

## Cross-Account DNS Access

Instead of changing the hosted zone directly, the DNS add-ons' roles assume their environment's DNS role in the management account, where the hosted zone lives, and use it to change the records. The shared stack creates one DNS role per environment (dev, prd and the factory), and each role can only change its own environment's records, for example `*.dev.ssdp.tkpham.com` for dev.
