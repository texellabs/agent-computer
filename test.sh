#!/bin/bash
# Tries a build of the image before it is published: every agent answers its version, the
# Chromium of browser-use starts, the Claude Agent SDK imports, the Texel skill is in place, and
# every mark is there. The workflow runs it over SSH in a running container. Given a path, it also
# writes there what the build holds, as VERSIONS.md. Any failure stops the workflow, so `latest`
# stays the last good build.
set -euo pipefail
export PATH="/root/.local/bin:/usr/local/bin:$PATH"
out="${1:-}"

# The first line with text, without colors, and with | escaped for a table of Markdown.
first_line() {
  sed -e 's/\x1b\[[0-9;?]*[A-Za-z]//g' -e 's/|/\\|/g' | sed -n '/[^[:space:]]/{p;q;}'
}

rows=()
for entry in "Claude Code:claude" "Codex:codex" "OpenCode:opencode" "OpenClaw:openclaw" \
  "DeepSeek Harness:dsh" "Hermes Agent:hermes" "browser-use:browser-use"; do
  name="${entry%%:*}"
  command="${entry#*:}"
  output=$(timeout 120 "$command" --version < /dev/null 2>&1)
  version=$(printf '%s\n' "$output" | first_line)
  if [ -z "$version" ]; then
    echo "$name answered no version." >&2
    exit 1
  fi
  printf '%-18s %s\n' "$name" "$version"
  rows+=("| $name | \`$command\` | $version |")
done

chrome=$(find /root/.cache -type f \( -name chrome -o -name headless_shell \) -perm -u+x -print -quit 2> /dev/null || true)
if [ -z "$chrome" ]; then
  echo "The Chromium of browser-use is missing." >&2
  exit 1
fi
page=$(timeout 60 "$chrome" --headless --no-sandbox --disable-gpu --disable-dev-shm-usage \
  --dump-dom 'data:text/html,<p>texel</p>' 2> /dev/null || true)
if [[ "$page" != *"<p>texel</p>"* ]]; then
  echo "The Chromium of browser-use does not start: $chrome" >&2
  exit 1
fi
echo "Chromium           starts"

sdk=$(python3 -c 'import claude_agent_sdk, importlib.metadata as m; print(m.version("claude-agent-sdk"))')
echo "Claude Agent SDK   $sdk"

skill=/root/.agents/skills/texel/SKILL.md
for path in "$skill" /root/.claude/skills/texel/SKILL.md /root/.openclaw/skills/texel/SKILL.md \
  /root/.hermes/skills/texel/SKILL.md; do
  if [ ! -f "$path" ]; then
    echo "The Texel skill is missing: $path" >&2
    exit 1
  fi
done
skill_version=$(sed -n -E 's/^[[:space:]]*version:[[:space:]]*["'\'']?([^"'\'' ]+).*/\1/p' "$skill" | head -n 1)
echo "Texel skill        ${skill_version:-installed}"

for name in node claude-code codex opencode openclaw deepseek-harness hermes browser-use claude-agent-sdk texel-skill; do
  if [ ! -f "/texel/done/$name" ]; then
    echo "The mark of $name is missing." >&2
    exit 1
  fi
done
if [ ! -f /texel/ready ]; then
  echo "The image is not marked ready." >&2
  exit 1
fi
echo "Every agent is set up."

if [ -n "$out" ]; then
  . /etc/os-release
  {
    echo "# Versions"
    echo
    echo "What a new Texel agent computer holds, from the build of $(date -u +%Y-%m-%d). Every build takes the newest release of each agent."
    echo
    echo "| Agent | Start it with | Version |"
    echo "| --- | --- | --- |"
    printf '%s\n' "${rows[@]}"
    echo "| Claude Agent SDK | \`import claude_agent_sdk\` in Python | $sdk |"
    echo "| Texel skill | Claude Code, Codex, OpenCode, OpenClaw, and Hermes Agent load it | ${skill_version:-installed} |"
    echo
    echo "| Base | Version |"
    echo "| --- | --- |"
    echo "| Ubuntu | $PRETTY_NAME |"
    echo "| Node.js | $(node --version) |"
    echo "| Python | $(python3 --version | cut -d ' ' -f 2) |"
    echo "| uv | $(uv --version | cut -d ' ' -f 2) |"
  } > "$out"
fi
