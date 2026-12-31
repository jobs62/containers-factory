# T3 Code, its ACP agents and coding tools. The release artifact hashes below
# pin the exact upstream files; bump each version and both architecture hashes
# together. ocr-acp is experimental and is built from the matching OCR tag.
ARG GO_IMAGE=docker.io/library/golang:1.26.10-alpine@sha256:87c65a688975c0b1d4585d204874c45ca78354670e3a5f11368c5a492303d696
ARG BASE_IMAGE=docker.io/library/debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979

FROM ${GO_IMAGE} AS ocr-acp-build
ARG OCR_SOURCE_REV=6b811e1eb01efb9dc5512e2c879af69ae5db1af3
ARG OCR_SOURCE_SHA256=72ec0383351cd1e3ca13822e8597409489a90ca7850732c68dbe02390ec770fd
RUN apk add --no-cache curl
WORKDIR /src
RUN curl -fsSL "https://github.com/alibaba/open-code-review/archive/${OCR_SOURCE_REV}.tar.gz" -o /tmp/ocr-src.tar.gz \
    && echo "${OCR_SOURCE_SHA256}  /tmp/ocr-src.tar.gz" | sha256sum -c - \
    && tar -xzf /tmp/ocr-src.tar.gz --strip-components=1 \
    && cd acp && CGO_ENABLED=0 go build -trimpath -o /out/ocr-acp ./cmd/ocr-acp

FROM ${BASE_IMAGE} AS downloads
ARG TARGETARCH
ARG T3_VERSION=0.1.18
ARG OMP_VERSION=19.9.0
ARG OCR_VERSION=1.15.6
ARG CODEX_VERSION=0.180.0
ARG GH_VERSION=2.108.0
ARG NIX_VERSION=2.36.1
ARG DIRENV_VERSION=2.38.2
# amd64 and arm64 SHA-256 values are independently recorded from release assets.
ARG T3_SHA256_AMD64=f0e117ca1fd9319a6161db432f99db7f51ef26d59e1efdb5dd3001eab97f75b2
ARG T3_SHA256_ARM64=2ca70437fa3e5ab01db0c9f97a8d4a8e9cd5f774815522816536f1ba6ed09bb5
ARG OMP_SHA256_AMD64=567e8faef49761125e8ac6e0e6c02b299c2ca38d9d696f151d130da4d577d142
ARG OMP_SHA256_ARM64=7fddf0afd244832e5320b4007c00464dd5648f1b217579058163006ec5548524
ARG OCR_SHA256_AMD64=2b6d207f214d46984d70674796543d3ad0951a2e092bb3e780c99857cf24183b
ARG OCR_SHA256_ARM64=09da41453015cc132aecd502e120b771965a46f8dbc65c29505448e3bfb756a9
ARG CODEX_SHA256_AMD64=2cb8bcc392ab7d5a18e767bbd7350fbd88d499ada25d6ba7baaf33dc10b70cb2
ARG CODEX_SHA256_ARM64=bb96fb69894e0047233cb116a231cb14048c48245dd3a78cc4133925e5c580d8
ARG GH_SHA256_AMD64=09e70fd99387e52be0194131aafbac111d3404970ccc0a936f77654bba5f691e
ARG GH_SHA256_ARM64=46bb1b078dc84ce817b6a14dc1eeb3e1d7c7e6c16f61a84b73ed8a2f4466df02
ARG NIX_SHA256_AMD64=f2e2db957cdd61d1553e1080e984044413cf46c714ce06ba2e2cc9b84297e678
ARG NIX_SHA256_ARM64=ca50328973f037ebb2be99c06929b460c225360d400a41c7d31ea005138333ec
ARG DIRENV_SHA256_AMD64=148820a187930d36ca6a204504e5cdb30d8396cd1a97e64c3b3f10d793c11247
ARG DIRENV_SHA256_ARM64=ec2a32dbe2f19dd085bd9315a1b4ea88b55ec288aa7eabe8723490baf466cb23
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl xz-utils \
    && rm -rf /var/lib/apt/lists/*
RUN set -eu; \
    case "${TARGETARCH}" in \
      amd64) t3arch=x64; codexarch=x86_64; nixarch=x86_64-linux; direnvarch=amd64; t3sha="$T3_SHA256_AMD64"; ompsha="$OMP_SHA256_AMD64"; ocrsha="$OCR_SHA256_AMD64"; codexsha="$CODEX_SHA256_AMD64"; ghsha="$GH_SHA256_AMD64"; nixsha="$NIX_SHA256_AMD64"; direnvsha="$DIRENV_SHA256_AMD64" ;; \
      arm64) t3arch=arm64; codexarch=aarch64; nixarch=aarch64-linux; direnvarch=arm64; t3sha="$T3_SHA256_ARM64"; ompsha="$OMP_SHA256_ARM64"; ocrsha="$OCR_SHA256_ARM64"; codexsha="$CODEX_SHA256_ARM64"; ghsha="$GH_SHA256_ARM64"; nixsha="$NIX_SHA256_ARM64"; direnvsha="$DIRENV_SHA256_ARM64" ;; \
      *) printf 'Unsupported TARGETARCH: %s\n' "${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    fetch() { curl -fsSL --retry 3 "$1" -o "$2"; echo "$3  $2" | sha256sum -c -; }; \
    mkdir -p /out/t3 /out/codex /out/bin /out/nix /out/direnv; \
    fetch "https://github.com/pingdotgg/t3code/releases/download/v${T3_VERSION}/t3-${T3_VERSION}-linux-${t3arch}.tar.gz" /tmp/t3.tar.gz "$t3sha"; \
    tar -xzf /tmp/t3.tar.gz -C /out/t3 --strip-components=1; \
    fetch "https://github.com/can1357/oh-my-pi/releases/download/v${OMP_VERSION}/omp-linux-${t3arch}" /out/bin/omp "$ompsha"; \
    fetch "https://github.com/alibaba/open-code-review/releases/download/v${OCR_VERSION}/opencodereview-linux-${TARGETARCH}" /out/bin/ocr "$ocrsha"; \
    fetch "https://github.com/openai/codex/releases/download/rust-v${CODEX_VERSION}/codex-package-${codexarch}-unknown-linux-musl.tar.gz" /tmp/codex.tar.gz "$codexsha"; \
    tar -xzf /tmp/codex.tar.gz -C /out/codex; \
    fetch "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_${TARGETARCH}.tar.gz" /tmp/gh.tar.gz "$ghsha"; \
    tar -xzf /tmp/gh.tar.gz -C /tmp; \
    cp "/tmp/gh_${GH_VERSION}_linux_${TARGETARCH}/bin/gh" /out/bin/gh; \
    fetch "https://releases.nixos.org/nix/nix-${NIX_VERSION}/nix-${NIX_VERSION}-${nixarch}.tar.xz" /tmp/nix.tar.xz "$nixsha"; \
    tar -xJf /tmp/nix.tar.xz -C /out/nix --strip-components=1; \
    fetch "https://github.com/direnv/direnv/releases/download/v${DIRENV_VERSION}/direnv.linux-${direnvarch}" /out/direnv/direnv "$direnvsha"; \
    chmod 0755 /out/bin/* /out/direnv/*

FROM ${BASE_IMAGE} AS nix-install
# Single-user Nix for an unprivileged container: no daemon, no build users,
# no setuid helpers. Store and database stay writable by the image user.
COPY --from=downloads /out/nix /tmp/nix-installer
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 1000 agent \
    && useradd --uid 1000 --gid 1000 --create-home --shell /bin/bash agent \
    && mkdir -m 0755 /nix && chown 1000:1000 /nix
ENV HOME=/home/agent \
    NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
USER 1000:1000
RUN /tmp/nix-installer/install --no-daemon --no-channel-add --no-modify-profile

FROM ${BASE_IMAGE}
# git and system CAs are required by the agents, gh and outbound HTTPS.
# tini reaps child processes; no container runtime/socket is included.
RUN apt-get update \
    && apt-get install -y --no-install-recommends bash ca-certificates curl fish git openssh-client procps ripgrep tini zsh \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --gid 1000 agent \
    && useradd --uid 1000 --gid 1000 --create-home --shell /bin/bash agent \
    && mkdir -p /workspace && chown 1000:1000 /workspace
COPY --from=downloads /out/t3 /opt/t3
COPY --from=downloads /out/codex /opt/codex
COPY --from=downloads /out/bin/ /usr/local/bin/
COPY --from=ocr-acp-build /out/ocr-acp /usr/local/bin/ocr-acp
COPY --from=nix-install --chown=1000:1000 /nix /nix
COPY --from=downloads /out/direnv /opt/direnv
COPY --chmod=0755 files/direnv /usr/local/bin/direnv
# argv0 "sh": bash skips BASH_ENV at startup and keeps odd env names on exec.
RUN ln -s /bin/bash /opt/direnv/sh
COPY files/nix.conf /etc/nix/nix.conf
COPY files/hooks.sh /etc/direnv/hooks.sh
COPY files/posix-exports.sh /etc/direnv/posix-exports.sh
COPY files/profile-direnv.sh /etc/profile.d/direnv.sh
COPY files/zshenv /etc/zshenv
COPY files/direnv.fish /etc/fish/conf.d/direnv.fish
RUN printf '\n# t3code: load the dev environment of $PWD\n. /etc/direnv/hooks.sh\n' >> /etc/bash.bashrc \
    && printf '\n# t3code: load the dev environment of $PWD\n. /etc/direnv/hooks.sh\n' >> /etc/zsh/zshenv \
    && chmod 0755 /etc/direnv/posix-exports.sh \
    && ln -s /nix/var/nix/profiles/per-user/agent/profile /home/agent/.nix-profile \
    && ln -s /opt/t3/t3 /usr/local/bin/t3 \
    && ln -s /opt/codex/bin/codex /usr/local/bin/codex \
    && test -x /usr/local/bin/t3 && test -x /usr/local/bin/omp \
    && test -x /usr/local/bin/ocr && test -x /usr/local/bin/ocr-acp \
    && test -x /usr/local/bin/gh && test -x /usr/local/bin/codex \
    && test -x /opt/direnv/direnv \
    && test -x /usr/local/bin/direnv \
    && test -x /usr/bin/zsh && test -x /usr/bin/fish \
    && test -x /etc/direnv/posix-exports.sh \
    && test -x /nix/var/nix/profiles/per-user/agent/profile/bin/nix \
    && /nix/var/nix/profiles/per-user/agent/profile/bin/nix --version \
    && /usr/local/bin/direnv --version
ENV HOME=/home/agent \
    BASH_ENV=/etc/direnv/hooks.sh \
    NIX_SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt \
    PATH=/usr/local/bin:/usr/bin:/bin
USER 1000:1000
WORKDIR /workspace
EXPOSE 3773
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/t3"]
# Run the supported web-mode server. Upstream prints a one-time pairing
# credential at startup: Kubernetes log access must be restricted.
CMD ["serve", "--host", "0.0.0.0", "--port", "3773"]
LABEL org.opencontainers.image.title="t3code" \
      org.opencontainers.image.description="T3 Code with OMP, Open Code Review, Codex and GitHub CLI" \
      org.opencontainers.image.source="https://github.com/jobs62/containers-factory"
