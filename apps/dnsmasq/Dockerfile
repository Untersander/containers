# syntax=docker/dockerfile:1
# check=skip=InvalidDefaultArgInFrom

ARG BASE_IMAGE
FROM ${BASE_IMAGE}
# The package of the base image's Alpine release, its version becomes the image version (target "version"
# in docker-bake.hcl). The nftset build is the reason for this image (nftset= for allowlists), fail if the
# option is missing
RUN \
    apk add --no-cache dnsmasq-dnssec-nftset \
    && dnsmasq --version | grep -q ' nftset' \
    && rm -rf /tmp/*
ENTRYPOINT ["/usr/sbin/dnsmasq", "--keep-in-foreground"]
