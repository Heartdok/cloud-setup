# kryn-oracle — the sysroot the frozen Kryn oracle (kryn-rust) expects: its nightly (KRYN_NIGHTLY_PIN, with
# rustc-dev, rust-src, llvm-tools-preview) in our rustup, and the link KRYN_RUSTUP_LINK (default
# /home/kevin/.rustup, the path baked into the binary when it was built) to that rustup. Without the link
# the oracle cannot find the nightly's standard library and every check comes back failed or UNKNOWN.
# The binary itself is a private asset; a repo's session layer fetches it and runs a canary proof.
# shellcheck shell=bash

# shellcheck disable=SC2034 # read by lib/common.sh requires_of
requires="rust"

kryn_env() {
  if [ "$RO_HOME" = 1 ]; then RUSTUP_HOME="$OPT/rustup"; CARGO_HOME="$OPT/cargo"; else RUSTUP_HOME="$HOME/.rustup"; CARGO_HOME="$HOME/.cargo"; fi
  export RUSTUP_HOME CARGO_HOME
  KRYN_LINK="${KRYN_RUSTUP_LINK-/home/kevin/.rustup}"
}

# The nightly's host standard library, where the oracle looks for it.
kryn_std() { ls -d "$1/toolchains/$KRYN_NIGHTLY_PIN"-*/lib/rustlib/*/lib 2>/dev/null | head -1; }

kryn_toolchain() {
  [ -n "$(kryn_std "$RUSTUP_HOME")" ] && return 0
  "$CARGO_HOME/bin/rustup" toolchain install "$KRYN_NIGHTLY_PIN" --profile minimal \
    -c rustc-dev,rust-src,llvm-tools-preview >/dev/null 2>&1 \
    || { echo "kryn-oracle: rustup toolchain install $KRYN_NIGHTLY_PIN failed" >&2; return 1; }
}

# The link, made or repaired; a real directory there is left alone (someone's own rustup).
kryn_link() {
  [ -n "$KRYN_LINK" ] || return 0
  [ "$(readlink "$KRYN_LINK" 2>/dev/null)" = "$RUSTUP_HOME" ] && return 0
  if [ -e "$KRYN_LINK" ] && [ ! -L "$KRYN_LINK" ]; then
    [ -n "$(kryn_std "$KRYN_LINK")" ] && return 0
    echo "kryn-oracle: $KRYN_LINK is a directory without $KRYN_NIGHTLY_PIN; left alone" >&2; return 1
  fi
  local parent; parent="$(dirname "$KRYN_LINK")"
  { mkdir -p "$parent" 2>/dev/null && ln -sfn "$RUSTUP_HOME" "$KRYN_LINK" 2>/dev/null; } \
    || { can_root && $SUDO mkdir -p "$parent" && $SUDO ln -sfn "$RUSTUP_HOME" "$KRYN_LINK"; } \
    || { echo "kryn-oracle: cannot link $KRYN_LINK (no root)" >&2; return 1; }
}

kryn_have() { [ -n "$(kryn_std "${KRYN_LINK:-$RUSTUP_HOME}")" ]; }

setup() { kryn_env; kryn_toolchain && kryn_link && kryn_have; }

# A snapshot keeps the link, but a session whose HOME moved (or an image reset /home) gets it again.
session() { kryn_env; kryn_have || { kryn_toolchain && kryn_link; }; }

drift() { kryn_env; kryn_have || echo kryn-oracle; }   # reconcile: the pinned nightly, reachable by the link
reconcile() { setup; }

status() {
  kryn_env
  if kryn_have; then echo "kryn-oracle=$KRYN_NIGHTLY_PIN"
  elif [ -n "$(kryn_std "$RUSTUP_HOME")" ]; then echo "kryn-oracle=FAIL(no-link:$KRYN_LINK)"
  else echo "kryn-oracle=missing"; fi
}
