# RustDesk API Web
# 基于 Vue3 + Element Plus 的后台, 适用于 [RustDesk API](https://github.com/lejianwen/rustdesk-api)

<a href="https://github.com/vuejs/vue-next">
    <img src="https://img.shields.io/badge/vue-^3.2.16-brightgreen.svg" alt="vue3">
  </a>
  <a href="https://github.com/element-plus/element-plus">
    <img src="https://img.shields.io/badge/element--plus-^2.8.2-brightgreen.svg" alt="element-plus">
  </a>
  <a href="https://github.com/lejianwen/Gwen-admin/blob/master/LICENSE">
    <img src="https://img.shields.io/github/license/mashape/apistatus.svg" alt="license">
  </a>

# 安装步骤

```shell
git clone https://github.com/lejianwen/rustdesk-api-web
cd rustdesk-api-web   
npm install

// 本地开发
npm run dev

// 打包
npm run build

```

# Docker

The image serves the admin UI with nginx and is meant to be the **only published entry point** in front of the
rustdesk-api backend. The backend itself stays on an internal Docker network.

```
client ──► ui (nginx, :8080)
             ├─ /_admin/*   → static UI from this image
             └─ everything  → $API_UPSTREAM (Go backend: /api/*, /webclient/, /upload/, OIDC, …)
```

Prebuilt multi-platform images (`linux/amd64`, `linux/arm64`, `linux/arm/v7`) are published by
`.github/workflows/docker.yml` to GHCR as `ghcr.io/<owner>/rustdesk-api-web:<version>` and `:latest` on every `v*.*.*`
tag; `latest` is skipped for pre-releases (`v1.2.3-rc1`), and tags that are not `vMAJOR.MINOR.PATCH[-prerelease]` fail
the run. Pushes to `master` only check that the image builds. A manual run ("Run workflow") publishes only from a version
tag or `master` (tagged `master`) with *publish* checked; on any other branch it only builds. GHCR needs no secrets
(the workflow uses `GITHUB_TOKEN`).

Docker Hub is optional: the same tags are also pushed to `docker.io/<DOCKER_USERNAME>/rustdesk-api-web` when both
repository secrets `DOCKER_USERNAME` and `DOCKER_ACCESS_TOKEN` are set, unless the repository variable
`SKIP_DOCKER_HUB` is `true` (a manual run also has a *skip_docker_hub* checkbox). Without the secrets the workflow
publishes to GHCR only.

`/` redirects to `/_admin/` in nginx itself; the backend never sees that request.

```shell
docker build -t rustdesk-api-web .
docker run -d -p 21114:8080 --network <backend-network> -e API_UPSTREAM=http://api:21114 rustdesk-api-web
```

| Variable          | Default            | Meaning |
|-------------------|--------------------|---------|
| `API_UPSTREAM`    | `http://api:21114` | Backend URL, `scheme://host:port` without a path (a trailing `/` is stripped; anything else makes the container refuse to start). The name is re-resolved every 10 s, so a restarted backend container is picked up without restarting nginx. |
| `NGINX_RESOLVER`  | `127.0.0.11`       | DNS server used to resolve `API_UPSTREAM` (Docker's embedded DNS). |
| `TRUSTED_PROXIES` | *(empty)*          | Comma-separated IPs/CIDRs of a TLS reverse proxy in front of this container. Empty = the TCP peer is the client. |
| `REAL_IP_HEADER`  | `X-Forwarded-For`  | Header that the trusted proxy puts the client IP in (only used with `TRUSTED_PROXIES`). |

- Runs as non-root (uid 101) and listens on **8080**.
- `X-Forwarded-For` / `X-Real-IP` sent to the backend are always **overwritten** with the client IP (never appended), so
  clients cannot spoof the IP the backend uses for login rate limiting and bans.
- Uploads are limited to 20 MB (`client_max_body_size`).
