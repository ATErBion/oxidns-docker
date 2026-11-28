[English](README.md)

# oxidns-docker

基于 Alpine Linux 的最小化 [OxiDNS](https://github.com/svenshi/oxidns) Docker 镜像。

## 为什么做这个镜像？

官方 OxiDNS 镜像基于 `busybox:musl`。busybox 二进制有几百个符号链接指向它，而 MikroTik RouterOS 统计容器大小时，会把每个符号链接都算成一份完整拷贝——官方镜像在 RouterOS 上显示约 540 MB，实际内容只有几 MB。

这个镜像改用 `alpine:3.22`，RouterOS 显示的是真实大小（约 10 MB），而且自带可用的 shell（RouterOS 容器联网需要用到）。

## Tags

| Tag | 说明 |
| --- | --- |
| `latest` | 完整镜像，带 WebUI（`:9199`） |
| `latest-no-webui` | 更小的镜像，不带 WebUI，适合无界面纯 DNS 使用 |

两个 tag 都是多架构：`linux/amd64` 和 `linux/arm64`。

## 使用

```sh
docker pull ghcr.io/aterbion/oxidns:latest
```

把自己的 `config.yaml` 挂载到 `/etc/oxidns-config/config.yaml` 运行：

```sh
docker run -d \
  --name oxidns \
  -p 53:53/udp -p 53:53/tcp -p 9199:9199/tcp \
  -v /path/to/config.yaml:/etc/oxidns-config/config.yaml \
  ghcr.io/aterbion/oxidns:latest
```

配置文件格式见 [OxiDNS 文档](https://github.com/svenshi/oxidns)。

## 构建

每次推送到 `main` 分支后由 GitHub Actions 自动构建。Dockerfile 从上游 release 下载对应架构的 OxiDNS 预编译二进制，打包进 Alpine 镜像。
