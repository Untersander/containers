target "docker-metadata-action" {}

variable "APP" {
  default = "dnsmasq"
}

variable "BASE_IMAGE" {
  // Renovate updates it (customManagers in .renovaterc.json5)
  default = "docker.io/library/alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf"
}

variable "SOURCE" {
  default = "https://thekelleys.org.uk/dnsmasq/doc.html"
}

group "default" {
  targets = ["image-local"]
}

target "image" {
  inherits = ["docker-metadata-action"]
  args = {
    BASE_IMAGE = "${BASE_IMAGE}"
  }
}

target "image-local" {
  inherits = ["image"]
  output = ["type=docker"]
  tags = ["${APP}:local"]
}

target "image-all" {
  inherits = ["image"]
  # buildkitd runs on cp-0 (amd64) without QEMU
  platforms = [
    "linux/amd64"
  ]
}

target "test" {
  contexts = {
    app = "target:image"
  }
  dockerfile-inline = <<EOT
FROM app
RUN dnsmasq --test
EOT
  output = ["type=cacheonly"]
}

// No VERSION: the image has the dnsmasq package of its Alpine release, the release workflow takes the
// version for the tags from here (2.92_p2-r0)
target "version" {
  contexts = {
    app = "target:image"
  }
  dockerfile-inline = <<EOT
FROM app AS info
RUN awk '/^P:/ { name = substr($0, 3) } /^V:/ && name == "dnsmasq-dnssec-nftset" { print substr($0, 3) }' \
      /lib/apk/db/installed > /version
FROM scratch
COPY --from=info /version /
EOT
  output = ["type=local,dest=version"]
}
