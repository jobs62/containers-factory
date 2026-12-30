# T3 Code image

Headless T3 Code server with the tools needed by coding and review agents:

- T3 Code `0.1.18` and its web/MCP server;
- Oh My Pi `19.9.0` (`omp`, including `omp acp`);
- Alibaba Open Code Review `1.15.6` (`ocr`) and the experimental `ocr-acp` built from that release's source;
- Codex CLI `0.180.0`, GitHub CLI `2.108.0`, git and standard CA certificates.

All application executables are baked into the image. Upstream release assets are verified against SHA-256 values committed in the Dockerfile; this pins their bytes, not publisher provenance. OCI base images use manifest-list digest pins. Bump a tool's version and both architecture hashes together; keep the OCR source revision/hash in sync with `OCR_VERSION`. `VERSION` controls the published image tag and initially matches T3's version; bump it for image-only revisions too.

The Dockerfile handles `amd64` and `arm64` artifact names. The factory workflow currently builds and smokes only the runner's default architecture; it does **not** publish a multi-platform image. No browser or language build toolchains are bundled.

## Runtime

Runs as `1000:1000`; T3 starts in the foreground with `tini` and listens on `0.0.0.0:3773`. This is a network listener, not an authentication boundary: expose it only through a trusted private route with TLS and T3's authentication. **Upstream `t3 serve` prints a one-time pairing credential at startup**, so anyone who can read pod logs may be able to redeem it until it expires or is used. Restrict log access and do not copy startup output or MCP credentials into chat. Do not consider the image safe to deploy where pod logs are broadly readable.

Mount persistent writable storage at `/home/agent` (T3 settings, sessions, provider state and credentials) and `/workspace` (repositories/worktrees). A fresh volume must be writable by UID/GID 1000, e.g. using an appropriate Kubernetes `fsGroup`. Back up both. T3 is a single-server stateful service; avoid concurrent writers to the same home. Provider credentials are configured at runtime, not built into the image.

The server and every provider/agent run inside the same container. Git worktrees are not security sandboxes, and an agent can read everything its user can access. Do not mount a container runtime socket or Kubernetes ServiceAccount token by default; control network egress and repository permissions independently.

## Agents

T3's own Codex provider can find `codex` on PATH. For Oh My Pi, configure a local ACP provider with command `/usr/local/bin/omp` and argument `acp`.

For OCR, configure another local ACP provider with command `/usr/local/bin/ocr-acp` and arguments `--ocr-binary`, `/usr/local/bin/ocr`. This adapter is experimental; `/review` and `/scan` use OCR's configured model and credentials. Natural-language parsing additionally needs the adapter's separate parser configuration; neither is configured by selecting a T3 model. See [OCR's ACP docs](https://github.com/alibaba/open-code-review/tree/v1.15.6/acp) and [T3's ACP docs](https://github.com/pingdotgg/t3code/blob/v0.1.18/docs/user/providers-acp.md).

The binaries are included; provider registration/authentication is **not** automatically seeded by the image. T3-to-OMP and T3-to-OCR integration requires a live end-to-end check with actual model credentials.

## Proxy compatibility

No proxy or credential is baked in. Inject `HTTP_PROXY`, `HTTPS_PROXY` and `NO_PROXY` at deployment time and provide a **public** interception CA certificate (never the CA private key). Configure the actual clients' trust stores, and test git HTTPS, `gh`, each provider and T3's MCP/WebSocket path independently: Node/Bun, Go and Rust clients do not necessarily use proxy or custom CA environment variables identically. In particular, the current `jobs62/mitmproxy` documentation states that it does not relay WebSockets or HTTP/2; avoid sending T3's websocket/MCP traffic through it. Token injection depends on an explicitly configured matching proxy policy, not this image; never treat the proxy itself as an authorization boundary.

## Smoke test

`./smoke-test.sh` builds and starts the image; CI passes `IMAGE` and `SKIP_BUILD=1` to test the built image. It checks tool versions and the T3 HTTP listener. No external provider account is needed. The test does not prove OAuth, ACP provider registration or real model execution.
