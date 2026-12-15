# C++ development image with a general toolset; add project libraries (Qt etc.)
# on top. Used with VS Code (Dev Containers, see .devcontainer/) and nvim.
FROM docker.io/library/ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential cmake ninja-build gdb clangd clang-format \
        git openssh-client curl ca-certificates ripgrep fd-find unzip locales \
        python3 python3-pip python3-venv \
        lua5.1 liblua5.1-0-dev luarocks \
        universal-ctags  nodejs npm bat tree \
    && rm -rf /var/lib/apt/lists/* \
    && ln -s /usr/bin/fdfind /usr/local/bin/fd \
    && locale-gen en_US.UTF-8

# Ubuntu's nvim is too old for most lazy.nvim configs; use the upstream release.
ARG NVIM_VERSION=stable
RUN curl -fsSL https://github.com/neovim/neovim/releases/download/${NVIM_VERSION}/nvim-linux-x86_64.tar.gz \
      | tar -xz -C /opt \
    && ln -s /opt/nvim-linux-x86_64/bin/nvim /usr/local/bin/nvim

# The base image ships user "ubuntu" (uid 1000); rename it to "dev".
# compose maps the host user onto uid 1000, so files in /work stay yours.
RUN usermod -l dev -d /home/dev -m ubuntu \
    && groupmod -n dev ubuntu

# Rootless podman inside the container, for container work without the host.
# With recommends: they bring uidmap, slirp4netns, fuse-overlayfs, crun etc.
# dev's subordinate ids must lie inside the outer container's 0-65536 range
# (and skip dev's own 1000), not the usual 100000+.
# Ubuntu's setuid-root newuidmap runs as uid 0, which doesn't own dev's user
# namespace, so the kernel refuses the write; file capabilities keep it as dev.
RUN apt-get update && apt-get install -y podman podman-compose libcap2-bin \
    && rm -rf /var/lib/apt/lists/* \
    && printf 'dev:1:999\ndev:1001:64535\n' | tee /etc/subuid > /etc/subgid \
    && chmod u-s /usr/bin/newuidmap /usr/bin/newgidmap \
    && setcap cap_setuid,cap_setfcap=ep /usr/bin/newuidmap \
    && setcap cap_setgid,cap_setfcap=ep /usr/bin/newgidmap
COPY containers.conf /etc/containers/containers.conf

# Claude Code CLI, installed as root: no self-update, rebuild the image instead.
RUN curl -fsSL https://claude.ai/install.sh | HOME=/opt/claude bash \
    && chmod -R a+rX /opt/claude
ENV PATH="/opt/claude/.local/bin:${PATH}"

# uv (Python package manager), into /usr/local/bin so dev can use it too.
RUN curl -LsSf https://astral.sh/uv/install.sh \
      | env UV_INSTALL_DIR=/usr/local/bin UV_NO_MODIFY_PATH=1 sh

# Mount points must exist and be owned by dev: podman copies the image's
# ownership into a named volume on first use, otherwise they end up root-owned.
USER dev
RUN mkdir -p /home/dev/.config/nvim \
             /home/dev/.local/share/nvim \
             /home/dev/.local/state/nvim \
             /home/dev/.vscode-server \
             /home/dev/.cache \
             /home/dev/.claude \
             /home/dev/.claude-private \
             /home/dev/.local/share/containers \
    && mkdir -m 700 /home/dev/.ssh /tmp/runtime

ENV LANG=en_US.UTF-8
WORKDIR /work
CMD ["sleep", "infinity"]
