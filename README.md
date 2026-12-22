# containers

Container images for [home-ops](https://github.com/Untersander/home-ops), based on [home-operations/containers](https://github.com/home-operations/containers): one folder per app or release channel in [`apps/`](./apps) with a `Dockerfile` and a `docker-bake.hcl`. The bake file holds the base image (`BASE_IMAGE`, the Dockerfile's `FROM`) and the app's `VERSION`, and Renovate keeps both up to date.

The source is on the cluster's Forgejo (`git.k8s.garden/jan/containers`) and mirrored to [github.com/Untersander/containers](https://github.com/Untersander/containers).

| App | Image | Contents |
| --- | --- | --- |
| [dnsmasq](./apps/dnsmasq) | `ghcr.io/untersander/dnsmasq`, `git.k8s.garden/jan/dnsmasq` | Alpine's `dnsmasq-dnssec-nftset` (dnsmasq with nftables sets) in the version of the base image's Alpine release, entrypoint `dnsmasq --keep-in-foreground` |
| [bazarr](./apps/bazarr) | `ghcr.io/untersander/bazarr`, `git.k8s.garden/jan/bazarr` | Stable GitHub release |
| [bazarr-develop](./apps/bazarr-develop) | Same image, pre-release tags | GitHub pre-release |
| [prowlarr](./apps/prowlarr) | `ghcr.io/untersander/prowlarr`, `git.k8s.garden/jan/prowlarr` | Stable GitHub release (`master` branch) |
| [prowlarr-develop](./apps/prowlarr-develop) | Same image, pre-release tags | Pre-release (`develop` branch) |
| [radarr](./apps/radarr) | `ghcr.io/untersander/radarr`, `git.k8s.garden/jan/radarr` | Stable GitHub release (`master` branch) |
| [radarr-develop](./apps/radarr-develop) | Same image, pre-release tags | Pre-release (`develop` branch) |
| [sabnzbd](./apps/sabnzbd) | `ghcr.io/untersander/sabnzbd`, `git.k8s.garden/jan/sabnzbd` | Stable GitHub release |
| [sabnzbd-develop](./apps/sabnzbd-develop) | Same image, pre-release tags | GitHub pre-release |
| [sonarr](./apps/sonarr) | `ghcr.io/untersander/sonarr`, `git.k8s.garden/jan/sonarr` | Stable GitHub release (`main` branch) |
| [sonarr-develop](./apps/sonarr-develop) | Same image, pre-release tags | Pre-release (`develop` branch) |

## Tags

Like home-operations: the semantic version (`2.92.0`), the upstream version without the Alpine release (`2.92_p2`) and `rolling`.
dnsmasq has no `VERSION`: it installs the package of its Alpine release, and the workflow takes the version for the tags from the built image (bake target `version`).
Rebuilds (new Alpine base, new `-rN` package, the weekly refresh) overwrite the tags, so pin the digest: `ghcr.io/untersander/dnsmasq:2.92.0@sha256:...`.

Pre-releases are semver, from `TAG` in the bake file, plus `rolling-dev`: `5.0.0-dev.2870` for Sonarr, Radarr and Prowlarr, `1.6.3-beta.23` for Bazarr and `5.2.0-beta.2` for SABnzbd (upstream `5.2.0Beta2`). Semver has no fourth number and Docker tags can't contain `+`, so the upstream build number is the last pre-release identifier.

Stable tags need no Renovate rule: docker versioning, Renovate's default, ignores `-dev` tags as another flavour of the image. To follow pre-releases, use a three-part or pre-release tag and add this rule in the repository that uses the image:

```json5
{
  description: 'Follow Sonarr pre-releases',
  matchPackageNames: ['ghcr.io/untersander/sonarr'],
  versioning: 'semver',
  ignoreUnstable: false,
}
```

| Tag | Without the rule | With the rule |
| --- | --- | --- |
| `4.0.20` | Stable releases | Stable releases and pre-releases |
| `5.0.0-dev.2870` | No updates | Stable releases and pre-releases |
| `4.0.20.3014` | Stable releases | No updates, not semver |

A stable release sorts above its own pre-releases, so `4.0.19-dev.3011` is skipped if `4.0.19` is already out, and following resumes at the next pre-release of a higher version.

## Builds

[`.forgejo/workflows/release.yaml`](./.forgejo/workflows/release.yaml) runs on pushes to `main` and every morning, on the rootless buildkitd in the cluster (home-ops [`apps/buildkit`](https://github.com/Untersander/home-ops/tree/main/apps/buildkit)).
The runner has no Docker, so the job uses a standalone `buildx` with the remote driver and the bake files work the same as locally.

It compares every app with its image on ghcr.io ([`app-status.sh`](./.forgejo/scripts/app-status.sh)) and builds the app if:

- its version has no image yet (new version or new app; dnsmasq: no `rolling` image),
- the image was built from other files: each image carries the git tree hash of its app folder in the label `garden.k8s.containers.inputs`, so a new base image or any other change in the folder rebuilds it,
- or the image is older than 7 days: then it is rebuilt without cache, so it picks up Alpine package updates (for dnsmasq also new releases of its package).

It tests that they start and pushes them to both registries.
An app that fails is not pushed and keeps its last image, while the others carry on. Its image is still behind, so the next run tries it again.

- Test: the `test` target in each bake file starts the app in a build step and waits for HTTP 200 ([`tests/startup.sh`](./tests/startup.sh)). Build steps on the builder share a network, so the channels of an app test on different ports.
- Manual: Actions → Release → Run workflow, with the app name (optionally without cache).

Build locally with Docker:

```bash
cd apps/dnsmasq
docker buildx bake                     # image-local: dnsmasq:local in the local Docker (other apps: <app>:<version>)
docker run --rm dnsmasq:local --version
docker buildx bake version             # dnsmasq only: writes the package version to version/version
docker buildx bake test                # the startup test, other apps need --allow=fs.read=../../tests
```

## Renovate

Renovate runs once a day in the cluster with the renovate-operator from home-ops ([infra/renovate](https://git.k8s.garden/jan/home-ops/src/branch/main/infra/renovate)), as the Forgejo bot account `renovate`, with the rules in [`.renovaterc.json5`](./.renovaterc.json5).
It merges all updates in that run without waiting for a build, majors included: the build on `main` is the test, because an app that fails is not pushed. App updates share one commit, as Renovate restarts only once per run and separate branches could not all merge.
Renovate also moves the base images (`BASE_IMAGE` in the bake files) to new Alpine releases: `alpine:3.24.4` to `3.25.0`, and `python:3.14.11-alpine3.24` to `-alpine3.25`, as the Python rule counts the Alpine release in the tag as part of the version. New Python patches merge like that too, but a new Python minor opens a pull request per app folder (`renovate/<app>-python`), merged by hand once the app supports that Python: Bazarr, for example, tests up to a certain minor in CI and warns about newer ones on startup. A closed pull request makes Renovate skip that version.
Nothing else names the Alpine release: the Python apps get the linuxserver wheel index of their release from the bake file (`ALPINE_RELEASE`, from `BASE_IMAGE`), and dnsmasq installs its package without a version.
Stable versions come from GitHub releases, where Renovate skips releases marked as pre-release. The Sonarr, Radarr and Prowlarr `-develop` apps follow the `develop` branch through the Servarr update services (`customDatasources`, same as home-operations). A new Sonarr major needs a bump of `version=` in `sonarr-develop`. The Bazarr and SABnzbd `-develop` apps take only the pre-releases from GitHub.

## Setup

1. Actions on: repository → Settings → Units → Actions.
2. Secrets (repository → Settings → Actions → Secrets, or once for all repositories under user settings):

   | Secret | Value |
   | --- | --- |
   | `REGISTRY_TOKEN` | Forgejo access token with `package` read/write |
   | `GHCR_TOKEN` | GitHub classic token with `write:packages` |

3. Mirror to GitHub: repository → Settings → Repository → Push mirrors, `https://github.com/Untersander/containers.git` with a GitHub token that can push to it.
4. After the first push of a new app: on GitHub, set the ghcr.io package visibility to public (Package settings → Change visibility). Packages pushed with a token start out private. The `org.opencontainers.image.source` label links the package to the GitHub repository.
