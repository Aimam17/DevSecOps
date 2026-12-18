# Hardened Python base: minimal Debian, non-root user, no build tools at runtime.
# Renovate pins every FROM to a digest (renovate.json: pinDigests). Rebuild weekly to pick up OS patches.
FROM python:3.12-slim-bookworm
RUN apt-get update \
 && apt-get upgrade -y --no-install-recommends \
 && apt-get install -y --no-install-recommends ca-certificates tini \
 && rm -rf /var/lib/apt/lists/* \
 && groupadd --gid 10001 app && useradd --uid 10001 --gid app --no-create-home --shell /usr/sbin/nologin app
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1
USER 10001:10001
ENTRYPOINT ["/usr/bin/tini", "--"]
