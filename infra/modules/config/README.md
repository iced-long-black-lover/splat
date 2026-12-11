# Config

This module reads `platform.yaml` at the root of the repo, checks it, and gives its values to the stacks. `platform.yaml` is the only place that holds the account values of the platform: the region, the state bucket, the AWS accounts and their profiles, the DNS zone and the GitHub organization.

`platform.yaml` is not in git. To make it, copy `platform.example.yaml` and set your own values.

> [!NOTE]
> We use this module to read and check the values of `platform.yaml` in one place and for use by every stack. For example, an account ID that is not 12 digits stops every stack with the same error. `splat` also reads the state backend settings from this module.

## Checks

The module stops the plan with a clear error if an account ID is not 12 digits, or if the GitHub organization ID is not a number. Put both in quotes in `platform.yaml`, so that YAML keeps them as text and does not remove leading zeros.

## No Providers

The module has no providers and no resources. Thus Terraform knows its values before the plan starts, and the stacks can use them in their provider blocks.

## State Backend

Terraform sets up the state backend first, before it reads any module. Thus the `backend "s3"` block of a stack cannot use the values of this module, and must get them when `init` runs. The block holds only the `key` of the state file.

`splat` reads the bucket, the profile and the region from this module and passes them to `terraform init`. For example, for the factory stack `splat init` runs:

```bash
terraform init -backend-config=bucket=<state_bucket> -backend-config=profile=<factory profile> -backend-config=region=<region>
```

Run `init` through `splat`, not with `terraform init`.
