#!/usr/bin/env bash
# Prints why the app in the current directory needs a build, or nothing if its image is up to date:
#   missing  no image for this version yet (new version, new app or a failed build)
#   stale    the image is older than REFRESH_DAYS, rebuild without cache for Alpine package updates
#   changed  the image was built from other files: new base image, Dockerfile, bake file, ...
# The inputs of an image are the git tree of its app folder, pushed as the label below. A failed build
# leaves the old image, so the next run finds it again.
# Needs GHCR_REGISTRY and buildx; REFRESH_DAYS defaults to 7
set -euo pipefail

label=garden.k8s.containers.inputs
refresh_days=${REFRESH_DAYS:-7}

ref=$(bash "$(dirname "$0")/app-tags.sh" | sed -n 1p)
if ! config=$(buildx imagetools inspect "${GHCR_REGISTRY}/${ref}" --format '{{json .Image}}' 2>/dev/null); then
  echo missing
  exit 0
fi
# A single platform gives the image config, several give one config per platform: take the oldest
config=$(jq -c 'if has("config") then . else [.[]] | min_by(.created) end' <<< "$config")

# Seconds since the build, fromdateiso8601 takes no fractional seconds
age=$(jq 'now - (.created | sub("\\.[0-9]+"; "") | fromdateiso8601) | floor' <<< "$config")
# The schedule runs once a day at the same time: an hour of slack, so day 7 rebuilds and not day 8
if (( age > refresh_days * 86400 - 3600 )); then
  echo stale
  exit 0
fi

# The git tree hash of the app folder, the push step labels the image with the same command
inputs=$(git rev-parse HEAD:./)
# A variable of its own, so set -e stops on a jq error instead of it reading as "changed".
# Not $label: a keyword in jq 1.6, the runner's version
built_from=$(jq -r --arg key "$label" '.config.Labels[$key] // ""' <<< "$config")
if [[ "$built_from" != "$inputs" ]]; then
  echo changed
fi
