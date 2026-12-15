# arbiter-tools — prebuilt Arbiter dev-tool release CLI (sync/status/rollback/pin/run); built once from the
# repo's crates/tools/arbiter-tools into $OPT/arbiter-tools so sessions can fetch verified bench/ops binaries
# from R2 or rivendell's shared store instead of compiling them from source.
# shellcheck shell=bash

# shellcheck disable=SC2034 # read by lib/common.sh requires_of
requires="rust"

at_env() {
  if [ "$RO_HOME" = 1 ]; then RUSTUP_HOME="$OPT/rustup"; CARGO_HOME="$OPT/cargo"; else RUSTUP_HOME="$HOME/.rustup"; CARGO_HOME="$HOME/.cargo"; fi
  export RUSTUP_HOME CARGO_HOME
  AT_DIR="$OPT/arbiter-tools"
  AT_BIN="$AT_DIR/bin/arbiter-tools"
  AT_HASH_FILE="$AT_DIR/hash"
}

at_repo() {
  local r
  while IFS= read -r r; do
    [ -n "$r" ] && [ -f "$r/crates/tools/arbiter-tools/Cargo.toml" ] && { echo "$r"; return 0; }
  done <<< "${REPOS:-${REPO:-}}"
  return 1
}

at_hash() { # repo → 16-hex source digest across arbiter-tools and tools-release
  local r="$1" files=() f
  for f in \
    "$r/crates/tools/Cargo.lock" \
    "$r/crates/tools/arbiter-tools/Cargo.toml" \
    "$r/crates/toolkit/tools-release/Cargo.toml" \
    "$r"/crates/tools/arbiter-tools/src/*.rs \
    "$r"/crates/toolkit/tools-release/src/*.rs; do
    [ -f "$f" ] && files+=("$f")
  done
  [ ${#files[@]} -gt 0 ] || return 1
  if command -v sha256sum >/dev/null 2>&1; then
    cat "${files[@]}" | sha256sum | cut -c1-16
  else
    cat "${files[@]}" | shasum -a 256 | cut -c1-16
  fi
}

at_have() {
  [ -x "$AT_BIN" ] || return 1
  local r want
  r="$(at_repo)" || return 0
  want="$(at_hash "$r")" || return 1
  [ "$(cat "$AT_HASH_FILE" 2>/dev/null)" = "$want" ]
}

at_link() {
  [ -x "$AT_BIN" ] || return 1
  # Preserve cloud-env's lazy wrapper on $BIN when already installed; it execs $AT_BIN.
  if [ -e "$BIN/arbiter-tools" ] && grep -q 'cloud-env arbiter-tools wrapper' "$BIN/arbiter-tools" 2>/dev/null; then
    mirror_bin arbiter-tools
    return 0
  fi
  link arbiter-tools "$AT_BIN"
}

at_build() {
  local r want tmp cargo_bin
  r="$(at_repo)" || return 0
  want="$(at_hash "$r")" || { echo "arbiter-tools: cannot hash source in $r" >&2; return 1; }
  cargo_bin="${CARGO_HOME}/bin/cargo"
  [ -x "$cargo_bin" ] || cargo_bin="$(command -v cargo 2>/dev/null || true)"
  [ -x "$cargo_bin" ] || { echo "arbiter-tools: cargo missing" >&2; return 1; }
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/arbiter-tools-build.XXXXXX")"
  if "$cargo_bin" build --release --locked --quiet \
      --manifest-path "$r/crates/tools/Cargo.toml" \
      -p arbiter-tools --target-dir "$tmp/target" >/dev/null 2>&1 \
      && [ -x "$tmp/target/release/arbiter-tools" ]; then
    local rc
    mkdir -p "$AT_DIR/bin" \
      && install -m 755 "$tmp/target/release/arbiter-tools" "$AT_BIN" \
      && printf '%s\n' "$want" > "$AT_HASH_FILE"
    rc=$?
    rm -rf "$tmp"
    return $rc
  fi
  rm -rf "$tmp"
  echo "arbiter-tools: cargo build failed" >&2
  return 1
}

setup() {
  at_env
  at_have || at_build || return 1
  [ -x "$AT_BIN" ] || return 0
  at_link
}

session() {
  at_env
  if [ -x "$AT_BIN" ]; then at_link
  else setup; fi
}

drift() {
  at_env
  at_repo >/dev/null || return 0
  if ! at_have || [ ! -x "$BIN/arbiter-tools" ] || [ -n "$(mirror_stale arbiter-tools)" ]; then
    echo arbiter-tools
  fi
}

reconcile() { setup; }

status() {
  at_env
  if [ -x "$AT_BIN" ]; then
    local h; h="$(cat "$AT_HASH_FILE" 2>/dev/null)"
    echo "arbiter-tools=${h:-present}"
  else
    echo "arbiter-tools=missing"
  fi
}
