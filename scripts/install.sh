#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
# Copyright (c) 2026 The H Project Contributors
#
# Install shade and register its freedesktop desktop entry and icon.
# Supports local checkouts (`./scripts/install.sh`) and remote invocation:
#   curl -fsSL https://raw.githubusercontent.com/hlangdev/shade/main/scripts/install.sh | sh

set -eu

usage() {
  cat <<'EOF'
Usage: install.sh [options]

Options:
  --prefix=<dir>    Install prefix (default: $HOME/.local)
  --data-dir=<dir>  XDG data dir for desktop entry and icon
  --ref=<git-ref>   Branch, tag, or commit when downloading source (default: main)
  --sha256=<hex>    Expected SHA-256 checksum for the downloaded source tarball
  --no-build        Install an existing build/shade binary without rebuilding
  -h, --help        Show this help
EOF
}

is_valid_ref() {
  case "$1" in
    ""|-*|/*|*..*|*//*) return 1 ;;
  esac
  case "$1" in
    *[!A-Za-z0-9._/-]*) return 1 ;;
  esac
  return 0
}

is_valid_sha256() {
  [ "${#1}" -eq 64 ] || return 1
  case "$1" in
    *[!0-9a-fA-F]*) return 1 ;;
  esac
  return 0
}

find_hlc() {
  if command -v hlc >/dev/null 2>&1; then
    command -v hlc
    return 0
  fi
  if [ -x "$HOME/.local/bin/hlc" ]; then
    printf '%s\n' "$HOME/.local/bin/hlc"
    return 0
  fi
  return 1
}

compute_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print tolower($1)}'
    return 0
  fi
  if command -v sha256 >/dev/null 2>&1; then
    sha256 -q "$1" | tr 'A-F' 'a-f'
    return 0
  fi
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print tolower($1)}'
    return 0
  fi
  return 1
}

escape_desktop_exec() {
  # Escape % first for desktop entry field codes, then quote if needed.
  awk -v s="$1" 'BEGIN {
    gsub(/%/, "%%", s)
    sq = sprintf("%c", 39)
    if (index(s, sq) > 0 || s ~ /[ \t\n"\\><~|&;$*?#()`]/) {
      gsub(/\\/, "\\\\", s)
      gsub(/"/, "\\\"", s)
      gsub(/`/, "\\`", s)
      gsub(/\$/, "\\$", s)
      print "\"" s "\""
    } else {
      print s
    }
  }'
}

write_desktop_entry() {
  src="$1"
  dst="$2"
  exec_raw="$3"
  exec_quoted="$(escape_desktop_exec "$exec_raw")"

  awk -v te="$exec_raw" -v ex="$exec_quoted" '
    /^TryExec=/ { print "TryExec=" te; has_te = 1; next }
    /^Exec=/    { print "Exec=" ex; has_ex = 1; next }
    { print }
    END {
      if (!has_te) print "TryExec=" te
      if (!has_ex) print "Exec=" ex
    }
  ' "$src" > "$dst.new"
  chmod 0644 "$dst.new"
  mv -f "$dst.new" "$dst"
}

detect_local_repo() {
  case "$0" in
    /*|./*|../*|*/*) ;;
    *) return 1 ;;
  esac
  [ -f "$0" ] || return 1
  script_dir="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
  cand="$(CDPATH= cd -- "$script_dir/.." && pwd)"
  if [ -f "$cand/h.toml" ] && [ -f "$cand/assets/shade.desktop" ] && [ -f "$cand/assets/shade.svg" ]; then
    if grep -q '^name = "shade"$' "$cand/h.toml" 2>/dev/null; then
      printf '%s\n' "$cand"
      return 0
    fi
  fi
  return 1
}

main() {
  prefix="${PREFIX:-$HOME/.local}"
  data_dir=""
  ref="${SHADE_REF:-main}"
  expected_sha256="${SHADE_SHA256:-}"
  no_build=0
  repo_slug="hlangdev/shade"

  for arg in "$@"; do
    case "$arg" in
      --prefix=*) prefix="${arg#--prefix=}" ;;
      --data-dir=*) data_dir="${arg#--data-dir=}" ;;
      --ref=*) ref="${arg#--ref=}" ;;
      --sha256=*) expected_sha256="${arg#--sha256=}" ;;
      --no-build) no_build=1 ;;
      -h|--help) usage; exit 0 ;;
      *)
        printf 'install.sh: unknown option: %s\n' "$arg" >&2
        usage >&2
        exit 2
        ;;
    esac
  done

  os_name="$(uname -s)"
  case "$os_name" in
    Linux|FreeBSD) ;;
    *)
      printf 'install.sh: unsupported OS (%s); shade currently supports Linux and FreeBSD only.\n' "$os_name" >&2
      exit 1
      ;;
  esac

  if [ -z "$prefix" ]; then
    printf 'install.sh: --prefix must not be empty.\n' >&2
    exit 2
  fi

  case "$prefix" in
    /*) ;;
    *) prefix="$(pwd)/$prefix" ;;
  esac

  if [ -z "$data_dir" ]; then
    if [ "$prefix" = "$HOME/.local" ] && [ -n "${XDG_DATA_HOME:-}" ]; then
      data_dir="$XDG_DATA_HOME"
    else
      data_dir="$prefix/share"
    fi
  fi

  tmpdir=""
  cleanup() {
    if [ -n "$tmpdir" ] && [ -d "$tmpdir" ]; then
      rm -rf "$tmpdir"
    fi
  }
  trap cleanup EXIT INT TERM

  src_dir=""
  if src_dir="$(detect_local_repo)"; then
    :
  else
    if ! is_valid_ref "$ref"; then
      printf 'install.sh: invalid --ref value: %s\n' "$ref" >&2
      exit 2
    fi
    if [ -n "$expected_sha256" ] && ! is_valid_sha256 "$expected_sha256"; then
      printf 'install.sh: invalid --sha256 value (expected 64 hex characters).\n' >&2
      exit 2
    fi
    if ! command -v curl >/dev/null 2>&1; then
      printf 'install.sh: curl is required to download shade source.\n' >&2
      exit 1
    fi
    if ! command -v tar >/dev/null 2>&1; then
      printf 'install.sh: tar is required to extract shade source.\n' >&2
      exit 1
    fi
    if ! find_hlc >/dev/null 2>&1; then
      printf 'install.sh: hlc compiler not found in PATH or %s/.local/bin.\n' "$HOME" >&2
      printf 'Install H first (https://github.com/hlangdev/h-lang), or on Linux Homebrew run:\n' >&2
      printf '  brew trust hlangdev/hlang && brew install hlangdev/hlang/shade\n' >&2
      exit 1
    fi

    tmpdir="$(mktemp -d)"
    archive="$tmpdir/shade.tar.gz"
    url="https://github.com/${repo_slug}/archive/${ref}.tar.gz"
    printf 'Downloading shade (%s)...\n' "$ref"
    curl -fsSL --proto '=https' --tlsv1.2 -o "$archive" "$url"

    if [ -n "$expected_sha256" ]; then
      actual_sha256="$(compute_sha256 "$archive")" || {
        printf 'install.sh: no SHA-256 tool found to verify --sha256.\n' >&2
        exit 1
      }
      expected_lower="$(printf '%s' "$expected_sha256" | tr 'A-F' 'a-f')"
      if [ "$actual_sha256" != "$expected_lower" ]; then
        printf 'install.sh: SHA-256 mismatch (expected %s, got %s).\n' "$expected_lower" "$actual_sha256" >&2
        exit 1
      fi
    fi

    mkdir -p "$tmpdir/src"
    tar -xzf "$archive" -C "$tmpdir/src" --strip-components=1
    src_dir="$tmpdir/src"
    if [ ! -f "$src_dir/h.toml" ] || [ ! -f "$src_dir/assets/shade.desktop" ] || [ ! -f "$src_dir/assets/shade.svg" ]; then
      printf 'install.sh: downloaded archive is missing expected shade files.\n' >&2
      exit 1
    fi
  fi

  if [ "$no_build" -eq 0 ]; then
    hlc_bin="$(find_hlc)" || {
      printf 'install.sh: hlc compiler not found in PATH or %s/.local/bin.\n' "$HOME" >&2
      exit 1
    }
    printf 'Building shade...\n'
    mkdir -p "$src_dir/build"
    (cd "$src_dir" && "$hlc_bin" build -O2 -o build/shade)
  fi

  if [ ! -x "$src_dir/build/shade" ]; then
    printf 'install.sh: missing executable %s/build/shade.\n' "$src_dir" >&2
    exit 1
  fi

  bin_dir="$prefix/bin"
  apps_dir="$data_dir/applications"
  icon_theme_dir="$data_dir/icons/hicolor"
  icons_dir="$icon_theme_dir/scalable/apps"

  mkdir -p "$bin_dir" "$apps_dir" "$icons_dir"

  cp "$src_dir/build/shade" "$bin_dir/shade.new"
  chmod 0755 "$bin_dir/shade.new"
  mv -f "$bin_dir/shade.new" "$bin_dir/shade"

  write_desktop_entry "$src_dir/assets/shade.desktop" "$apps_dir/shade.desktop" "$bin_dir/shade"

  cp "$src_dir/assets/shade.svg" "$icons_dir/shade.svg.new"
  chmod 0644 "$icons_dir/shade.svg.new"
  mv -f "$icons_dir/shade.svg.new" "$icons_dir/shade.svg"

  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$apps_dir" >/dev/null 2>&1 || true
  fi
  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "$icon_theme_dir" >/dev/null 2>&1 || true
  fi

  printf 'Installed shade:\n'
  printf '  Binary  : %s/shade\n' "$bin_dir"
  printf '  Desktop : %s/shade.desktop\n' "$apps_dir"
  printf '  Icon    : %s/shade.svg\n' "$icons_dir"
  case ":${PATH:-}:" in
    *":$bin_dir:"*) ;;
    *)
      printf '\nNote: %s is not in PATH. Launch Shade from your applications menu or add %s to PATH.\n' "$bin_dir" "$bin_dir"
      ;;
  esac
}

main "$@"
