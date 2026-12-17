# tailscale — the Tailscale client, installed only (joining a tailnet needs an auth key at session time)
# Sandboxes usually have no TUN device: run `tailscaled --tun=userspace-networking` and reach hosts
# through its SOCKS5 / HTTP proxy. Also installs ssh and OpenBSD netcat, so `ssh` can reach tailnet
# hosts through that proxy (ProxyCommand nc -X 5 -x localhost:1055 %h %p).
# shellcheck shell=bash

setup() {
  apt_install openssh-client netcat-openbsd || return 1
  command -v tailscaled >/dev/null || curl -fsSL https://tailscale.com/install.sh | $SUDO sh
}

status() {
  command -v tailscale >/dev/null && echo "tailscale=$(ver tailscale version)" || echo "tailscale=missing"
  command -v ssh >/dev/null || echo "ssh=missing"
}
