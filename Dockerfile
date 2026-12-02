# The image of every agent computer of Texel (https://texel.run): Ubuntu 24.04 with the agents of
# the day set up, so a new computer runs them as soon as it starts. The workflow
# .github/workflows/build.yml builds it every day and on every push, starts it, checks every agent
# over SSH (test.sh), and only then publishes it as ghcr.io/texellabs/agent-computer and writes
# what it holds to VERSIONS.md.
#
# Each step leaves /texel/done/<name>, and /texel/ready marks a complete image.
FROM ubuntu:24.04

LABEL org.opencontainers.image.source="https://github.com/texellabs/agent-computer" \
      org.opencontainers.image.title="Texel agent computer" \
      org.opencontainers.image.description="Ubuntu 24.04 with Claude Code, Codex, OpenCode, OpenClaw, Hermes Agent, browser-use, DeepSeek Harness, the Claude Agent SDK, and the Texel skill set up, built every day." \
      org.opencontainers.image.url="https://texel.run" \
      org.opencontainers.image.vendor="Texel" \
      org.opencontainers.image.licenses="MIT"

SHELL ["/bin/bash", "-euo", "pipefail", "-c"]
ENV DEBIAN_FRONTEND=noninteractive \
    HOME=/root \
    LANG=C.UTF-8 \
    TZ=Etc/UTC \
    PYTHONUNBUFFERED=1 \
    PIP_ROOT_USER_ACTION=ignore \
    PATH="/root/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

# The tools of a computer: SSH, tmux, git, Python 3.12, compilers for native packages, and the
# everyday tools of a shell. Each computer makes its own host keys when it starts, and SSH sessions
# get the UTF-8 locale, so the screens of the agents draw right in tmux.
RUN apt-get update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends \
        openssh-server tmux git git-lfs curl wget ca-certificates gnupg sudo \
        build-essential cmake pkg-config libatomic1 \
        python3 python3-dev python3-pip python3-venv \
        jq ripgrep fd-find less nano vim rsync zip unzip zstd xz-utils bzip2 \
        file lsof htop procps psmisc iproute2 iputils-ping dnsutils net-tools tzdata \
    && rm -f /etc/ssh/ssh_host_* \
    && echo "LANG=C.UTF-8" > /etc/default/locale \
    && ln -sf /usr/bin/fdfind /usr/local/bin/fd \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /texel/done

COPY sshd.conf /etc/ssh/sshd_config.d/texel.conf
COPY --chmod=755 start.sh /start.sh

# uv, which installs browser-use and the Claude Agent SDK.
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /usr/local/bin/

# Node 24, which OpenClaw (24.16 or later) and DeepSeek Harness (24.9 or later) need.
RUN curl -fsSL https://deb.nodesource.com/setup_24.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/* \
    && touch /texel/done/node

# The agents that npm carries, one layer each, so a computer pulls them side by side. The cache
# of npm leaves with each layer.
RUN npm install -g @anthropic-ai/claude-code && rm -rf /root/.npm && touch /texel/done/claude-code
RUN npm install -g @openai/codex && rm -rf /root/.npm && touch /texel/done/codex
RUN npm install -g opencode-ai && rm -rf /root/.npm && touch /texel/done/opencode
# OpenClaw asks npm to run its own install script; an npm that does not know --allow-scripts
# refuses the flag, so OpenClaw is asked for again without it.
RUN { npm install -g openclaw@latest --allow-scripts=openclaw || npm install -g openclaw@latest; } \
    && rm -rf /root/.npm \
    && touch /texel/done/openclaw
# The release of DeepSeek Harness is a release candidate, which only its tag `latest` reaches.
RUN npm install -g @deepseek-ai/dsh@latest && rm -rf /root/.npm && touch /texel/done/deepseek-harness

# Hermes Agent, by its own installer, which finds no terminal here and so asks nothing. The caches
# of uv and pip leave with each layer; the browsers in /root/.cache stay.
RUN curl -fsSL https://raw.githubusercontent.com/NousResearch/hermes-agent/main/scripts/install.sh | bash \
    && rm -rf /root/.cache/uv /root/.cache/pip /var/lib/apt/lists/* \
    && touch /texel/done/hermes

# browser-use and the Chromium it drives, with the libraries Chromium needs.
RUN uv tool install browser-use \
    && browser-use install \
    && rm -rf /root/.cache/uv /root/.cache/pip /var/lib/apt/lists/* \
    && touch /texel/done/browser-use

# The Claude Agent SDK for Python.
RUN uv pip install --system --break-system-packages claude-agent-sdk \
    && rm -rf /root/.cache/uv /root/.cache/pip \
    && touch /texel/done/claude-agent-sdk

# The Texel skill for the user, in ~/.agents/skills, which Codex and OpenCode read, and linked for
# Claude Code, OpenClaw, and Hermes Agent. Named one by one, since an agent that has never run has
# no folder for the installer to find.
RUN cd /root \
    && npx -y skills add texellabs/skills -g -a claude-code codex opencode openclaw hermes-agent -y \
    && rm -rf /root/.npm \
    && touch /texel/done/texel-skill

# Hermes Agent and browser-use put their commands in /root/.local/bin. They are linked into
# /usr/local/bin too, so every shell finds them whatever its PATH.
RUN for tool in /root/.local/bin/*; do if [ -x "$tool" ]; then ln -sf "$tool" /usr/local/bin/; fi; done \
    && touch /texel/ready

EXPOSE 22
CMD ["/start.sh"]
