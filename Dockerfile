# Admin UI for rustdesk-api, served by nginx as the single entry point in front
# of the Go backend. /_admin/* is served from this image, everything else is
# proxied to $API_UPSTREAM (default http://api:21114).

ARG NODE_IMAGE=node:22.23.5-alpine3.24
ARG NGINX_IMAGE=nginxinc/nginx-unprivileged:1.29.8-alpine3.23

# ---- build ----------------------------------------------------------------
FROM ${NODE_IMAGE} AS build
WORKDIR /app

# package-lock.json pins every package to registry.npmjs.org with integrity
# hashes; npm ci installs exactly that and fails on any mismatch.
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund --registry=https://registry.npmjs.org/

COPY . .
RUN npm run build

# ---- runtime --------------------------------------------------------------
FROM ${NGINX_IMAGE}

# Drop the stock welcome pages and default server; our config comes from the
# template below (rendered by the image's 20-envsubst-on-templates.sh).
USER root
RUN rm -f /usr/share/nginx/html/*.html /etc/nginx/conf.d/default.conf \
    && mkdir -p /etc/nginx/snippets
USER 101

ENV API_UPSTREAM=http://api:21114 \
    NGINX_RESOLVER=127.0.0.11 \
    TRUSTED_PROXIES= \
    REAL_IP_HEADER=X-Forwarded-For

COPY nginx/default.conf.template /etc/nginx/templates/default.conf.template
COPY nginx/security-headers.conf /etc/nginx/snippets/security-headers.conf
COPY --chmod=0755 nginx/16-api-upstream.envsh /docker-entrypoint.d/16-api-upstream.envsh
COPY --chmod=0755 nginx/25-real-ip.sh /docker-entrypoint.d/25-real-ip.sh
COPY --from=build /app/dist /usr/share/nginx/html/_admin

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD wget -qO /dev/null http://127.0.0.1:8080/_admin/ || exit 1
