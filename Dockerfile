# syntax=docker/dockerfile:1
# Minimal OxiDNS image for arm64 (RouterOS container)
# Based on official svenshi/oxidns packaging/docker/Dockerfile.runtime
# Downloads pre-built binary from GitHub release instead of building from source
# Uses scratch base to avoid BusyBox symlink size miscount in RouterOS

FROM alpine:3.22 AS runtime-files
RUN apk add --no-cache ca-certificates tzdata

ARG OXIDNS_VERSION=v1.7.1

# Download and extract oxidns binary + WebUI in alpine (has proper wget + SSL)
RUN wget -O /tmp/oxidns.tar.gz https://github.com/svenshi/oxidns/releases/download/${OXIDNS_VERSION}/oxidns-aarch64-unknown-linux-musl.tar.gz && tar -xzf /tmp/oxidns.tar.gz -C /tmp/ && rm /tmp/oxidns.tar.gz

FROM scratch

ARG OXIDNS_VERSION=v1.7.1

WORKDIR /etc/oxidns

# CA certs and timezone data (only UTC and Asia/Shanghai to save space)
COPY --from=runtime-files /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt
COPY --from=runtime-files /usr/share/zoneinfo/UTC /usr/share/zoneinfo/UTC
COPY --from=runtime-files /usr/share/zoneinfo/Asia/Shanghai /usr/share/zoneinfo/Asia/Shanghai
COPY --from=runtime-files /usr/share/zoneinfo/UTC /etc/localtime

# Copy pre-downloaded oxidns binary and WebUI from alpine stage
COPY --from=runtime-files --chmod=0755 /tmp/oxidns /usr/local/bin/oxidns
COPY --from=runtime-files /tmp/webui /etc/oxidns/webui
COPY --from=runtime-files /tmp/config.yaml /etc/oxidns/config.yaml

ENV OXIDNS_VERSION=${OXIDNS_VERSION}
ENV SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
ENV TZ=Asia/Shanghai

EXPOSE 53/udp
EXPOSE 53/tcp
EXPOSE 9199/tcp

ENTRYPOINT ["/usr/local/bin/oxidns"]
CMD ["start", "-c", "/etc/oxidns/config.yaml", "-d", "/etc/oxidns"]
