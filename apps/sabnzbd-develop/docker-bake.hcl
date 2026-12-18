target "docker-metadata-action" {}

// Same image as apps/sabnzbd
variable "APP" {
  default = "sabnzbd"
}

variable "BASE_IMAGE" {
  // Renovate updates it (customManagers in .renovaterc.json5)
  default = "docker.io/library/python:3.14.11-alpine3.25@sha256:9d944bbbe74e157fd2489f44c5217fdf29c5edde90a11f1a99626570ae0ce193"
}

variable "VERSION" {
  // renovate: datasource=github-releases depName=sabnzbd/sabnzbd versioning=loose
  default = "5.2.0RC4"
}

// Semver tag of the pre-release
variable "TAG" {
  default = lower(regex_replace(VERSION, "([A-Za-z]+)([0-9]+)$", "-$1.$2"))
}

variable "SOURCE" {
  default = "https://github.com/sabnzbd/sabnzbd"
}

group "default" {
  targets = ["image-local"]
}

target "image" {
  inherits = ["docker-metadata-action"]
  args = {
    BASE_IMAGE = "${BASE_IMAGE}"
    ALPINE_RELEASE = regex("alpine:?(3\\.[0-9]+)", BASE_IMAGE)[0]
    VERSION = "${VERSION}"
  }
}

target "image-local" {
  inherits = ["image"]
  output = ["type=docker"]
  tags = ["${APP}:${TAG}"]
}

target "image-all" {
  inherits = ["image"]
  # buildkitd runs on cp-0 (amd64) without QEMU
  platforms = [
    "linux/amd64"
  ]
}

// Needs --allow=fs.read=../../tests
target "test" {
  contexts = {
    app   = "target:image"
    tests = "../../tests"
  }
  dockerfile-inline = <<EOT
FROM app
RUN --mount=from=tests,target=/tests SABNZBD__PORT=18080 bash /tests/startup.sh 18080
EOT
  output = ["type=cacheonly"]
}
