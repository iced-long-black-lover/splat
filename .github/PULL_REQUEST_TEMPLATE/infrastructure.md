<!-- Title: a Conventional Commit, such as feat(dns): let cert-manager change records in the preview zone. -->

## What does this change do?

<!-- The resources and stacks it changes, most important first. -->

## Why is this change needed?

## Plan output

<!-- Paste the plan of each stack that changes, from splat plan. Add a <details> block per stack if it is long. -->

## Risk assessment

- [ ] Changes prd resources
- [ ] Destroys or replaces resources (`-/+` in the plan): list them below
- [ ] Changes IAM, security groups or what is open to the internet
- [ ] Changes the shared stack, which every environment uses

## Rollback plan

<!-- How to undo it, and whether a revert and apply is enough. -->

## Testing

- [ ] `terraform fmt` and `terraform validate` pass for each changed stack
- [ ] Plan reviewed, with no changes outside this PR's scope
- [ ] Applied in dev first

## After merge

<!-- What someone must run, such as splat apply, and what to check after it. -->
