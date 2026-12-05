# Texel agent computer

The image behind every agent computer on [Texel](https://texel.run): Ubuntu 24.04 with the agents
of the day set up and ready, so a new computer runs them the moment it starts.

| Agent | Start it with |
| --- | --- |
| Claude Code | `claude` |
| Codex | `codex` |
| OpenCode | `opencode` |
| OpenClaw | `openclaw onboard` |
| Hermes Agent | `hermes` |
| browser-use | `browser-use` |
| DeepSeek Harness | `dsh` |

The Claude Agent SDK for Python and the [Texel skill](https://github.com/texellabs/skills) come
with it, along with Node.js 24, Python 3.12, uv, git, tmux, ripgrep, and the build tools that
agents reach for.

## The newest agents, every day

A new image is built every day at 01:23 UTC. Each build takes the newest release of every agent,
starts the image, connects to it over SSH, and checks that every agent answers before the build
is published. A build that fails publishes nothing. [VERSIONS.md](VERSIONS.md) lists what the
latest build holds.

## On Texel

Start a Texel agent computer at [texel.run/computers](https://texel.run/computers). Each one runs
this image on 2, 4, or 8 vCPUs and is billed by the second in Texel credits. Its terminal opens in
the browser from a laptop or a phone, and SSH works too. Each agent signs in with your own account the first time you start it, and the agents
keep running when you close the page.

## Run it yourself

The image is for linux/amd64:

```sh
docker run -it --rm ghcr.io/texellabs/agent-computer bash
```

Started without a command, it runs an SSH server that takes the public keys in `PUBLIC_KEY`:

```sh
docker run -d -p 2222:22 -e PUBLIC_KEY="$(cat ~/.ssh/id_ed25519.pub)" ghcr.io/texellabs/agent-computer
ssh -p 2222 root@localhost
```

## License

[MIT](LICENSE)
