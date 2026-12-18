target "docker-metadata-action" {}

// Same image as apps/bazarr
variable "APP" {
  default = "bazarr"
}

variable "BASE_IMAGE" {
  // Renovate updates it (customManagers in .renovaterc.json5)
  default = "docker.io/library/python:3.14.11-alpine3.24@sha256:648478d95d4e8bc6962522ad90027fbef3ffce2cfe17f964138dfab8f2c5b6c7"
}

variable "VERSION" {
  // renovate: datasource=github-releases depName=morpheus65535/bazarr
  default = "v1.6.4-beta.3"
}

// Semver tag of the pre-release
variable "TAG" {
  default = regex_replace(VERSION, "^v", "")
}

variable "SOURCE" {
  default = "https://github.com/morpheus65535/bazarr"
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
RUN --mount=from=tests,target=/tests BAZARR__PORT=16767 bash /tests/startup.sh 16767
EOT
  output = ["type=cacheonly"]
}
