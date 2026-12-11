# Onboard an app

Use this guide to put an app repo on the platform and get a preview for a pull request. You do not change the platform repo.

## Before you start

- The app repo is in the `iced-long-black-lover` GitHub organization. The platform finds only repos in this organization.
- The app repo has these repository variables:

  | Variable | Value |
  | --- | --- |
  | `AWS_REGION` | `ap-southeast-2` |
  | `AWS_ACCOUNT_ID` | The factory account ID. Get it from the platform team. |
  | `ECR_REPOSITORY` | `splat-factory-artifacts-registry` |

- The app repo has the two workflows from [splat-app-1](https://github.com/iced-long-black-lover/splat-app-1). Copy these files into `.github/workflows/`:
  - `build-publish-image.yaml` builds and pushes the images.
  - `delete-preview-image.yaml` deletes the preview images when the pull request closes.

## Add a component

A component is one folder that holds a `Dockerfile` and an `splat.yaml` file. An app repo can have more than one component.

1. Make a folder for the component, for example `web/`.
2. Put the `Dockerfile` of the component in the folder. CI uses the folder as the build context.
3. Put an `splat.yaml` file next to the `Dockerfile`:

   ```yaml
   name: web
   port: 80
   expose: true
   ```

For all the fields, see the [splat.yaml reference](splat-yaml.md).

## Get a preview

1. Push a branch.
2. Open a pull request to `main`.
3. If the repo has no `preview` label, make the label in GitHub.
4. Add the `preview` label to the pull request.
5. Wait for the build workflow to complete.
6. If the component sets `expose: true`, open `https://pr-<number>-<name>-<repo>.preview.splat.tkpham.com`. Use the pull request number, the component name and the repo name.

The URL can fail for some minutes after the build. ArgoCD reads GitHub every 60 seconds, and the DNS record needs more time after that.

Each new commit on the pull request builds a new image, and the preview changes to that image.

If the build workflow fails in the "Find and validate components" step, read the error in the log. The error gives the file and the cause.

## After the pull request

- When you merge the pull request, CI builds each component again from `main`. The image tag is `<ulid>-<repo>-<name>-<sha>`. The ULID starts with the build time, so tags sort from oldest to newest. The platform does not deploy these images yet, because the dev stage of Kargo is not complete.
- When the pull request closes or merges, the platform deletes the preview app and the preview images. The empty namespace stays.
