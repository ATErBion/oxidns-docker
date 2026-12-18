# syntax=docker/dockerfile:1
# Minimal OxiDNS image (RouterOS container), multi-arch: linux/amd64 + linux/arm64
# Based on official svenshi/oxidns packaging/docker/Dockerfile.runtime
# Downloads pre-built binary from GitHub release instead of building from source
# Uses alpine base: has working shell (RouterOS needs it for networking), and
# reports accurate container-size (unlike busybox with 405 symlinks miscounted)
#
# Two targets:
#   with-webui (default): full image with WebUI on :9199
#   no-webui: smaller image without WebUI, for headless DNS-only use

FROM alpine:3.22 AS runtime-files
RUN apk add --no-cache ca-certificates tzdata

ARG OXIDNS_VERSION=v1.7.1
ARG TARGETARCH

# Download and extract oxidns binary + WebUI in alpine (has proper wget + SSL)
# TARGETARCH is set by Buildx: amd64 -> x86_64, arm64 -> aarch64
RUN case "${TARGETARCH}" in \
      amd64) OXIDNS_ARCH=x86_64 ;; \
      arm64) OXIDNS_ARCH=aarch64 ;; \
      *) echo "unsupported arch: ${TARGETARCH}" && exit 1 ;; \
    esac && \
    wget -O /tmp/oxidns.tar.gz https://github.com/svenshi/oxidns/releases/download/${OXIDNS_VERSION}/oxidns-${OXIDNS_ARCH}-unknown-linux-musl.tar.gz && tar -xzf /tmp/oxidns.tar.gz -C /tmp/ && rm /tmp/oxidns.tar.gz

FROM alpine:3.22 AS base

ARG OXIDNS_VERSION=v1.7.1

RUN apk add --no-cache ca-certificates tzdata

WORKDIR /etc/oxidns

# Timezone data (only UTC and Asia/Shanghai to save space)
COPY --from=runtime-files /usr/share/zoneinfo/UTC /usr/share/zoneinfo/UTC
COPY --from=runtime-files /usr/share/zoneinfo/Asia/Shanghai /usr/share/zoneinfo/Asia/Shanghai
COPY --from=runtime-files /usr/share/zoneinfo/UTC /etc/localtime

# Copy pre-downloaded oxidns binary from build stage
COPY --from=runtime-files --chmod=0755 /tmp/oxidns /usr/local/bin/oxidns

ENV OXIDNS_VERSION=${OXIDNS_VERSION}
ENV SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
ENV TZ=Asia/Shanghai

LABEL org.opencontainers.image.title="OxiDNS" \
      org.opencontainers.image.description="Minimal OxiDNS image for RouterOS containers (multi-arch)" \
      org.opencontainers.image.source="https://github.com/ATErBion/oxidns-docker" \
      org.opencontainers.image.url="https://github.com/svenshi/oxidns" \
      org.opencontainers.image.version="${OXIDNS_VERSION}" \
      org.opencontainers.image.licenses="MIT"

EXPOSE 53/udp
EXPOSE 53/tcp

# Healthcheck via DNS itself (busybox nslookup, no extra packages);
# in base so both with-webui and no-webui inherit it
HEALTHCHECK --interval=30s --timeout=5s --retries=3 CMD nslookup example.com 127.0.0.1 >/dev/null 2>&1 || exit 1

ENTRYPOINT ["/usr/local/bin/oxidns"]
CMD ["start", "-c", "/etc/oxidns-config/config.yaml", "-d", "/etc/oxidns"]

# Full image with WebUI (default target)
FROM base AS with-webui
COPY --from=runtime-files /tmp/webui /etc/oxidns/webui
EXPOSE 9199/tcp

# Smaller image without WebUI, for headless DNS-only use
FROM base AS no-webui
