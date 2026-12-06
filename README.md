# oxidns-docker

Minimal [OxiDNS](https://github.com/svenshi/oxidns) Docker image based on Alpine Linux.

## Why this image?

The official OxiDNS image is based on `busybox:musl`. The busybox binary has hundreds of symlinks pointing to it, and MikroTik RouterOS counts every symlink as a full copy when reporting container size — the official image shows up as ~540 MB even though the real content is only a few MB.

This image uses `alpine:3.22` instead, so RouterOS reports its true size (~10 MB). It also ships a working shell, which RouterOS containers need for networking.

## Tags

| Tag | Description |
| --- | --- |
| `latest` | Full image with WebUI (`:9199`) |
| `latest-no-webui` | Smaller image without WebUI, for headless DNS-only use |

Both tags are multi-arch: `linux/amd64` and `linux/arm64`.

## Usage

```sh
docker pull ghcr.io/aterbion/oxidns:latest
```

Run it with your own `config.yaml` mounted at `/etc/oxidns-config/config.yaml`:

```sh
docker run -d \
  --name oxidns \
  -p 53:53/udp -p 53:53/tcp -p 9199:9199/tcp \
  -v /path/to/config.yaml:/etc/oxidns-config/config.yaml \
  ghcr.io/aterbion/oxidns:latest
```

See the [OxiDNS documentation](https://github.com/svenshi/oxidns) for the config format.

## Healthcheck

Both tags include a built-in Docker `HEALTHCHECK` that probes the DNS service itself, using the `nslookup` applet from Alpine's built-in BusyBox userland (no extra packages):

```dockerfile
HEALTHCHECK --interval=30s --timeout=5s --retries=3 \
  CMD nslookup example.com 127.0.0.1 >/dev/null 2>&1 || exit 1
```

It runs a real DNS query against `127.0.0.1:53` every 30 seconds, so it verifies that name resolution actually works — including for the `latest-no-webui` tag, which has no WebUI port to probe. Note that the query goes through your configured upstreams, so an upstream outage will also mark the container unhealthy.

On MikroTik RouterOS, the container picks this up automatically as its default healthcheck (delete and recreate the container if you previously set `healthcheck-cmd` manually — clearing it disables the check instead of falling back to the image default). Combine it with `stop-on-unhealthy=yes` plus a restart policy for self-healing:

```
/container set oxidns stop-on-unhealthy=yes restart-policy=always restart-max-count=20 restart-interval=30s
```

The container is stopped when the check fails and restarted automatically, up to 20 times at 30-second intervals.

## Build

Built automatically by GitHub Actions on every push to `main`. The Dockerfile downloads the pre-built OxiDNS binary for the target architecture from the upstream release and packages it into an Alpine image.
