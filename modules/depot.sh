# depot — the Depot CLI (`depot`, DEPOT_PIN), sha256-verified; Depot CI workflows and runner sign-in
# Downloads the vendor's release tarball for this machine (amd64 or arm64), checks it against the
# pinned digest, and keeps it in $OPT/depot-<pin>. No sign-in: `depot login` (or DEPOT_TOKEN from
# the vault) is a session-time step.
# shellcheck shell=bash

depot_arch() { case "$(uname -m)" in x86_64|amd64) echo amd64 ;; aarch64|arm64) echo arm64 ;; *) return 1 ;; esac; }
depot_dest() { echo "$OPT/depot-${DEPOT_PIN}"; }
depot_have() { [ "$("$(depot_dest)/bin/depot" --version 2>/dev/null | awk '{print $3}')" = "$DEPOT_PIN" ] && [ -x "$BIN/depot" ]; }

setup() {
  local arch sha dest tmp rc
  dest="$(depot_dest)"
  if ! [ -x "$dest/bin/depot" ]; then
    arch="$(depot_arch)" || { echo "depot: no release for $(uname -m)" >&2; return 1; }
    case "$arch" in amd64) sha="$DEPOT_SHA256_AMD64" ;; arm64) sha="$DEPOT_SHA256_ARM64" ;; esac
    tmp="$(mktemp -d)"
    curl -fsSL --retry 3 --max-time 300 -o "$tmp/depot.tgz" \
        "https://dl-cdn.depot.dev/cli/v${DEPOT_PIN}/depot_${DEPOT_PIN}_linux_${arch}.tar.gz" \
      && echo "$sha  $tmp/depot.tgz" | sha256sum -c --status \
      && mkdir -p "$tmp/x" && tar -xzf "$tmp/depot.tgz" -C "$tmp/x" \
      && rm -rf "$dest" && mkdir -p "$OPT" && mv "$tmp/x" "$dest"
    rc=$?; rm -rf "$tmp"
    [ $rc = 0 ] || { echo "depot: download/verify/unpack failed ($DEPOT_PIN $arch)" >&2; return 1; }
  fi
  link depot "$dest/bin/depot" && depot_have
}

drift() { depot_have || echo depot; }   # reconcile: the pinned release
reconcile() { setup; }

status() { depot_have && echo "depot=$DEPOT_PIN" || echo "depot=missing"; }
