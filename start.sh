#!/bin/bash
# Starts a Texel agent computer: an SSH server that takes the public keys of PUBLIC_KEY, with host
# keys of its own, then /post_start.sh when one was written, then it stays up. The environment of
# the container stays out of the shells that SSH opens.
set -u

mkdir -p /root/.ssh /run/sshd
chmod 700 /root/.ssh
if [ -n "${PUBLIC_KEY:-}" ]; then
  printf '%s\n' "$PUBLIC_KEY" >> /root/.ssh/authorized_keys
  chmod 600 /root/.ssh/authorized_keys
fi
ssh-keygen -A
/usr/sbin/sshd || exit 1

if [ -f /post_start.sh ]; then
  bash /post_start.sh || echo "/post_start.sh failed." >&2
fi

exec sleep infinity
