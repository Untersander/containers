target "docker-metadata-action" {}

variable "APP" {
  default = "prowlarr"
}

variable "BASE_IMAGE" {
  // Renovate updates it (customManagers in .renovaterc.json5)
  default = "docker.io/library/alpine:3.25.1@sha256:deacde40308b959536d03736c06b3d40e090189155a25fe244ec5c606cf9dc2e"
}

variable "VERSION" {
  // renovate: datasource=github-releases depName=Prowlarr/Prowlarr versioning=loose
  default = "3.2.1.5871"
}

variable "SOURCE" {
  default = "https://github.com/Prowlarr/Prowlarr"
}

group "default" {
  targets = ["image-local"]
}

target "image" {
  inherits = ["docker-metadata-action"]
  args = {
    BASE_IMAGE = "${BASE_IMAGE}"
    VERSION = "${VERSION}"
  }
}

target "image-local" {
  inherits = ["image"]
  output = ["type=docker"]
  tags = ["${APP}:${VERSION}"]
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
RUN --mount=from=tests,target=/tests bash /tests/startup.sh 9696
EOT
  output = ["type=cacheonly"]
}
