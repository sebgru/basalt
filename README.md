# Basalt container image

A GPU-serving image for [Basalt v0.12.0](https://github.com/jesdga95/basalt/tree/v0.12.0)
(MIT). The source is pinned to commit `09a63c28966a905ba28752d74fd99a7ce970c961`;
the upstream Dockerfile's CUDA 13.4.3 / Ubuntu 24.04 build and runtime layout is
used, with `qwen4exp` as the sole architecture. The model is not in the image.
The host needs the NVIDIA container toolkit and a compatible driver. The server
runs as UID/GID 1000; `/data` must be writable by that user.

## Download the model once

On a machine with internet, curl, sha256sum and 34.4 GB of free space:

```sh
./scripts/download-model.sh ./models
```

This pins Hugging Face revision `e986e975935d96b01f491dd9f9bf4ca9dce112d5`
of `jesdga/Qwen4-35B-A3B-Basalt` (Apache-2.0). It resumes to a `.partial`
file, checks the exact 34,384,266,513-byte size and SHA-256
`09bc931b1a7b8e2544fcc2b9d8c567f72e778fd4b4cbad0d7c21f7a74e3d07c0`,
and only then moves it into place. A verified file is reused. If verification
fails, remove the `.partial` file and retry; an invalid existing final file
must be moved aside manually. Avoid concurrent downloaders to the same folder.

## Configuration and usage

The default `config.json` serves alias `qwen4` on port 8080, GPU 0,
8,192 context, int8 KV, with `ple-io: ram`. Lazy loading, idle unload, and
idle sleep are off by upstream default. `ple-io: ram` loads the n-gram table
into RAM; it does not guarantee all experts stay off disk. To override settings,
mount your own v2 JSON at `/etc/basalt/config.json`, or set `BASALT_CONFIG` to
another mounted path. Validate with `basalt config check FILE` inside the image.
The health probe reads the port from this config. Do not override the port via
CLI arguments unless you also adjust the health check.

Mount a nonempty API key file readable by UID 1000; the entrypoint refuses to
start without it, even on loopback. `BASALT_KEY_FILE` changes its path. Keep the
file out of Git and do not put the key in JSON or command-line arguments.
Network isolation is still essential: the API includes administrative model
control endpoints and can fetch media URLs when allowed. Limit callers and use
an allow-list proxy if those endpoints must be blocked. An internal Docker
network has no external route but still permits communication among its members;
connect only trusted clients, without exposing a host port.

Example `compose.yaml` (create `models`, `data` and the secret file first):

```yaml
services:
  basalt:
    image: ghcr.io/sebgru/basalt:0.1.0
    restart: unless-stopped
    gpus:
      - driver: nvidia
        device_ids: ["0"]
        capabilities: [gpu]
    mem_limit: 44g # provisional: measure actual use on the host
    read_only: true
    cap_drop: [ALL]
    tmpfs: [/tmp]
    volumes:
      - ./models:/models:ro
      - ./data:/data
      - ./basalt_api_key:/run/secrets/basalt_api_key:ro
    networks: [basalt_internal]
networks:
  basalt_internal:
    internal: true
```

GPU numbering inside the container is relative to the single exposed GPU.
Confirm the host's GPU 0 is free before starting. Set suitable ownership for
`data` and read permission for the key without making it public.

## Health and updates

The image probes `/health` every 30 seconds; success requires `loaded: true`.
The 30-minute start period is provisional for a large model and slow storage;
a failed load remains unhealthy. The server itself may answer before ready.

For an update, review the upstream release and compatibility, update the pinned
commit and (if needed) base and config, then run lint and CI build/smoke checks.
Update a deployment by selecting a reviewed version tag and recreating the
service; keep the prior tag for rollback. The model's own pin and checksum must
be reviewed separately.

## Releasing

Merging to the default branch publishes nothing. An image is released only when
a version tag is pushed. The tag must look like `vX.Y.Z` (for example
`v0.1.0`).

1. Review the pinned upstream commit, model pin/checksum and config.
2. Run `./scripts/lint.sh` and `./tests/smoke-test.sh basalt:test` locally or in
   the dev container.
3. Tag the reviewed commit and push the tag:

   ```sh
   git tag v0.1.0
   git push origin v0.1.0
   ```

The release workflow verifies the tag format, runs lint, builds and smoke-tests
the image, publishes `ghcr.io/sebgru/basalt` with the version tag, signs the
digest with cosign, and creates a GitHub release with generated notes.

## Development

Open the repository in the dev container (VS Code: *Reopen in Container*). It
provides Docker-in-Docker, the GitHub CLI with the host's credentials, and the
same pinned lint tools as CI. Run `./scripts/lint.sh` to match CI.
`./tests/smoke-test.sh basalt:test` tests a locally built image without a GPU or
model. Source builds require substantial runner disk space; set the repository
variable `RELEASE_RUNNER` to a suitable runner if GitHub-hosted space is not
sufficient. No model is downloaded during image build.
