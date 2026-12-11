# splat.yaml reference

Each folder that holds an `splat.yaml` file and a `Dockerfile` is one component. The `splat.yaml` file tells the platform how to run the image of the component.

## Fields

| Field | Required | Default | Meaning |
| --- | --- | --- | --- |
| `name` | Yes | | 1 to 15 lowercase letters, digits or hyphens. The name starts with a letter. Other components use this name to call the component. |
| `port` | Yes | | The port that the container listens on. 1 to 65535. |
| `expose` | No | `false` | If `true`, the component gets a public URL. |
| `healthPath` | No | `/` | The path that the readiness probe requests. It starts with `/`. |
| `replicas` | No | `1` | The number of pods. 1 to 3. |
| `resources.cpu`, `resources.memory` | No | `10m`, `64Mi` | The CPU request, and the memory request and limit. |

The preview chart rejects any other field.

## Checks in CI

The build workflow checks each `splat.yaml` file before it builds an image. The workflow fails if one of these conditions is true:

- The `name` does not match `^[a-z]([a-z0-9-]{0,13}[a-z0-9])?$`.
- The folder has no `Dockerfile` next to the `splat.yaml` file.
- Two `splat.yaml` files in the repo have the same `name`.
- The repo has no `splat.yaml` file.

## Names the platform makes

| Item | Format |
| --- | --- |
| Image tag for a pull request | `<repo>-pr-<number>-<name>-<head sha>` |
| Image tag for `main` | `<ulid>-<repo>-<name>-<sha>` |
| Preview URL | `https://pr-<number>-<name>-<repo>.preview.splat.tkpham.com` |
| Preview namespace | `preview-<repo>-<number>` |

All the components of one pull request share one namespace. They can call each other by `name`.

## Preview namespace limits

Each preview namespace gets a quota for all its components together:

| Limit | Value |
| --- | --- |
| CPU requests | `250m` |
| Memory requests | `256Mi` |
| Memory limits | `512Mi` |
| Pods | `10` |

Each container gets these values:

| Setting | CPU | Memory |
| --- | --- | --- |
| Default request, if the container sets none | `10m` | `64Mi` |
| Default limit, if the container sets none | | `128Mi` |
| Maximum | `250m` | `256Mi` |

The platform rejects a container that asks for more than the maximum.
