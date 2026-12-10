# Shared

This stack builds the resources that every cluster and app repository uses: the role for CI, the image registries, the platform's hosted zone and the DNS roles. They live in the management account.

Apply it first, because the `workload` and `factory` stacks read its outputs. See [Terraform stacks](../../../docs/design/terraform-stacks.md).

## Prerequisites

The stack does not create these, so they must exist in the management account:

- the GitHub Actions OIDC provider, for `https://token.actions.githubusercontent.com`
- the parent hosted zone, which delegates the platform's zone

## CI Role

GitHub Actions assumes this role through OIDC, so CI needs no long-lived AWS keys. The role trusts every repository in the GitHub organisation, pull requests included.

The role can push, sign and delete images in the two registries only. Cosign reads the manifest of a pushed image to sign it, and stores the signature in the same registry.

## Image Registries

All apps share one registry, and Backstage has its own. Both scan images on push. The workload accounts can pull from the app registry.

## Hosted Zone

The platform has its own hosted zone, delegated from the parent zone through an NS record.

- The zone can be deleted while external-dns records are still in it, so a teardown does not fail.
- The zone's negative caching time is 60 seconds. When a host looks up a preview hostname before external-dns creates it, the host and its router cache the "not found" answer for only a short time. This prevents developers from crashing out when a new preview doesn't load straight away.

## DNS Roles

One DNS role for each environment, which its add-ons assume to change records in the zone. See the [dns module](../../modules/dns/README.md). Each role can only change the names of its own environment:

| Environment | Names it can change                                    |
| ----------- | ------------------------------------------------------ |
| dev         | `*.dev.<zone>`, `*.preview.<zone>`                     |
| prd         | `*.<zone>`, except the dev, preview and platform names |
| factory     | `*.platform.<zone>`                                    |

Production owns the wildcard of the whole zone, so an explicit deny keeps it off the names of the other environments. The roles can only change A, AAAA, CNAME and TXT records, which include the TXT records of DNS-01 challenges.
