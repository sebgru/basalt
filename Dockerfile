# syntax=docker/dockerfile:1
# The source commit is the peeled upstream v0.12.0 tag.
FROM nvcr.io/nvidia/cuda:13.4.3-devel-ubuntu24.04 AS builder
ARG BASALT_COMMIT=09a63c28966a905ba28752d74fd99a7ce970c961
ARG BASALT_MODELS=qwen4exp
# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates cmake git ninja-build python3 && rm -rf /var/lib/apt/lists/*
WORKDIR /opt/basalt
RUN git init && git remote add origin https://github.com/jesdga95/basalt.git \
    && git fetch --depth 1 origin "${BASALT_COMMIT}" && git checkout --detach FETCH_HEAD \
    && test "$(git rev-parse HEAD)" = "${BASALT_COMMIT}" \
    && chmod -R a+rX,go-w serve tools data docs pyproject.toml uv.lock LICENSE THIRD_PARTY_LICENSES \
    && cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBASALT_MODELS="${BASALT_MODELS}" \
    && UV_PYTHON=/usr/bin/python3 UV_PYTHON_PREFERENCE=only-system UV_PYTHON_DOWNLOADS=never \
       cmake --build build -j"$(nproc)" \
    && rm -rf docs/img docs/community docs/assets

FROM nvcr.io/nvidia/cuda:13.4.3-runtime-ubuntu24.04
# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates libavcodec60 libavformat60 libavutil58 libswscale7 python3 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /opt/basalt
COPY --from=builder /opt/basalt/.venv /opt/basalt/.venv
COPY --from=builder /opt/basalt/bin /opt/basalt/bin
COPY --from=builder /opt/basalt/serve /opt/basalt/serve
COPY --from=builder /opt/basalt/tools /opt/basalt/tools
COPY --from=builder /opt/basalt/data /opt/basalt/data
COPY --from=builder /opt/basalt/docs /opt/basalt/docs
COPY --from=builder /opt/basalt/pyproject.toml /opt/basalt/uv.lock /opt/basalt/LICENSE /opt/basalt/THIRD_PARTY_LICENSES /opt/basalt/
COPY config.json /etc/basalt/config.json
COPY scripts/entrypoint.sh /usr/local/bin/basalt-entrypoint
COPY scripts/healthcheck.py /usr/local/bin/basalt-healthcheck
RUN python3 -m compileall -q -j 0 --invalidation-mode unchecked-hash /opt/basalt/serve /opt/basalt/tools /opt/basalt/.venv/lib \
    && if getent passwd ubuntu >/dev/null; then userdel ubuntu && rm -rf /home/ubuntu; fi \
    && if getent group ubuntu >/dev/null; then groupdel ubuntu; fi \
    && groupadd --gid 1000 basalt \
    && useradd --uid 1000 --gid basalt --home-dir /data --no-create-home --shell /usr/sbin/nologin basalt \
    && mkdir -p /data /models && chown basalt:basalt /data
ENV HOME=/data PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 \
    PATH=/opt/basalt/bin:$PATH BASALT_CONFIG=/etc/basalt/config.json BASALT_KEY_FILE=/run/secrets/basalt_api_key
USER 1000:1000
RUN .venv/bin/python -c "import serve.doctor"
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=10s --start-period=30m --retries=3 CMD ["python3", "/usr/local/bin/basalt-healthcheck"]
ENTRYPOINT ["/usr/local/bin/basalt-entrypoint"]
CMD ["serve"]
