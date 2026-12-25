# syntax=docker/dockerfile:1

# The release workflow keeps these three on the newest release that passed the
# smoke test. Change them together: a build and the CLI must speak the same
# protocol, and release.json in each release names the CLI it was built with.
ARG DASSI_VERSION=0.116.1
ARG DASSI_SHA256=af9fb4e259b85a2812334a5ca004d5fc5f4830f679e0f9ed2c84c3efde2a97ce
ARG DASSI_CLI_VERSION=0.8.1

# The Dassi standalone build, checked against its digest. The release workflow
# replaces this stage with a local folder to test an archive before publishing it.
FROM scratch AS archive
ARG DASSI_VERSION
ARG DASSI_SHA256
ADD --checksum=sha256:${DASSI_SHA256} \
  https://github.com/omnify-labs/dassi-sandbox/releases/download/v${DASSI_VERSION}/dassi-standalone-v${DASSI_VERSION}.tgz \
  /dassi-standalone.tgz

FROM node:22-trixie-slim
ARG DASSI_CLI_VERSION

RUN apt-get update \
 && apt-get install -y --no-install-recommends chromium ca-certificates fonts-liberation \
 && rm -rf /var/lib/apt/lists/*

RUN npm install -g "@dassi_ai/cli@${DASSI_CLI_VERSION}"

# The base image's own user 1000 (`node`), renamed: a folder mounted from a
# Linux host is most often owned by user 1000.
RUN usermod --login dassi --home /home/dassi --move-home node \
 && groupmod --new-name dassi node

# Owned by the browser's user: when Chromium loads the build it writes an index
# of the build's block rule into this folder, and refuses to load it otherwise.
RUN --mount=from=archive,target=/archive \
    mkdir -p /opt/dassi/extension \
 && tar -xzf /archive/dassi-standalone.tgz -C /opt/dassi/extension \
 && chown -R dassi:dassi /opt/dassi

COPY bin/dassi-sandbox /usr/local/bin/dassi-sandbox

USER dassi
WORKDIR /home/dassi

ENTRYPOINT ["dassi-sandbox"]
