# syntax=docker/dockerfile:1

# ---- Stage 1: build the security headers -----------------------------------
# The Content-Security-Policy needs a hash of every inline script. We compute
# the hashes from the real index.html, so the policy can never go stale.
FROM python:3.12-alpine AS headers
WORKDIR /build
ARG CSP_MODE=report-only
COPY tools/gen-security-headers.py ./
COPY index.html config.js ./
RUN python gen-security-headers.py \
      --index index.html --config config.js \
      --mode "$CSP_MODE" --out security-headers.conf

# ---- Stage 2: the final, small, non-root image ------------------------------
# stable-alpine follows the current nginx stable release. For stricter builds,
# pin this to a version tag or digest (Dependabot will propose updates).
FROM nginxinc/nginx-unprivileged:stable-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=headers /build/security-headers.conf /etc/nginx/snippets/security-headers.conf
COPY index.html config.js /usr/share/nginx/html/
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
  CMD wget -qO /dev/null http://127.0.0.1:8080/healthz || exit 1
