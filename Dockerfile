# syntax=docker/dockerfile:1
# Minimal OxiDNS image for arm64 (RouterOS container)
# Based on official svenshi/oxidns packaging/docker/Dockerfile.runtime
# Downloads pre-built binary from GitHub release instead of building from source
# Uses scratch base to avoid BusyBox symlink size miscount in RouterOS
# Reference: working oxidns container uses cmd=start -c /etc/oxidns-config/config.yaml -d /etc/oxidns

FROM alpine:3.22 AS runtime-files
RUN apk add --no-cache ca-certificates tzdata busybox

ARG OXIDNS_VERSION=v1.7.1

# Download and extract oxidns binary + WebUI in alpine (has proper wget + SSL)
RUN wget -O /tmp/oxidns.tar.gz https://github.com/svenshi/oxidns/releases/download/${OXIDNS_VERSION}/oxidns-aarch64-unknown-linux-musl.tar.gz && tar -xzf /tmp/oxidns.tar.gz -C /tmp/ && rm /tmp/oxidns.tar.gz

# Create minimal filesystem structure needed for scratch base
RUN mkdir -p /rootfs/tmp /rootfs/dev /rootfs/proc /rootfs/sys /rootfs/etc /rootfs/usr/local/bin /rootfs/etc/oxidns /rootfs/bin && chmod 1777 /rootfs/tmp && mknod /rootfs/dev/null c 1 3 && mknod /rootfs/dev/zero c 1 5 && mknod /rootfs/dev/urandom c 1 9 && mknod /rootfs/dev/random c 1 8 && cp /bin/busybox /rootfs/bin/busybox && ln -sf /bin/busybox /rootfs/bin/sh

FROM scratch

ARG OXIDNS_VERSION=v1.7.1

WORKDIR /etc/oxidns

# Copy minimal filesystem structure (includes busybox shell)
COPY --from=runtime-files /rootfs/ /

# CA certs and timezone data (only UTC and Asia/Shanghai to save space)
COPY --from=runtime-files /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
COPY --from=runtime-files /usr/share/zoneinfo/UTC /usr/share/zoneinfo/UTC
COPY --from=runtime-files /usr/share/zoneinfo/Asia/Shanghai /usr/share/zoneinfo/Asia/Shanghai
COPY --from=runtime-files /usr/share/zoneinfo/UTC /etc/localtime

# Copy pre-downloaded oxidns binary and WebUI from alpine stage
COPY --from=runtime-files --chmod=0755 /tmp/oxidns /usr/local/bin/oxidns
COPY --from=runtime-files /tmp/webui /etc/oxidns/webui

ENV OXIDNS_VERSION=${OXIDNS_VERSION}
ENV SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
ENV TZ=Asia/Shanghai
ENV PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

EXPOSE 53/udp
EXPOSE 53/tcp
EXPOSE 9199/tcp

ENTRYPOINT ["/usr/local/bin/oxidns"]
CMD ["start", "-c", "/etc/oxidns-config/config.yaml", "-d", "/etc/oxidns"]
