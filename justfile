# Roc project recipes. Pinned compiler lives in .roc-version.
# Phase 00 (recon) verifies the exact CLI subcommands and asset names and fixes this file if needed.

set dotenv-load := false

roc_dir := justfile_directory() / ".roc"
roc := roc_dir / "roc"

default:
    @just --list

# Install the pinned nightly into ./.roc and the roc-syntax MCP server
setup:
    #!/usr/bin/env bash
    set -euo pipefail
    tag="$(tr -d '[:space:]' < .roc-version)"
    case "$(uname -s)-$(uname -m)" in
      Linux-x86_64)  pat="*linux*x86_64*" ;;
      Linux-aarch64) pat="*linux*arm64*" ;;
      Darwin-arm64)  pat="*macos*apple_silicon*" ;;
      Darwin-x86_64) pat="*macos*x86_64*" ;;
      *) echo "unsupported platform" >&2; exit 1 ;;
    esac
    mkdir -p "{{roc_dir}}"
    tmp="$(mktemp -d)"
    if ! gh release download "$tag" -R roc-lang/nightlies -p "$pat" -D "$tmp"; then
      echo "Asset pattern '$pat' did not match. Assets for $tag:" >&2
      gh release view "$tag" -R roc-lang/nightlies --json assets -q '.assets[].name' >&2
      exit 1
    fi
    tar -xf "$tmp"/* -C "{{roc_dir}}" --strip-components=1
    "{{roc}}" version
    command -v roc-syntax-mcp >/dev/null || npm install -g github:Karakatiza666/roc-syntax-mcp

# Point .roc-version at a new nightly tag, e.g. just bump nightly-2026-12-20-abc1234
bump tag:
    echo "{{tag}}" > .roc-version && just setup && just ci

check:
    "{{roc}}" check main.roc 2>/dev/null || find . -name '*.roc' -not -path './.roc/*' -print0 | xargs -0 -n1 "{{roc}}" check

test:
    "{{roc}}" test main.roc

fmt:
    "{{roc}}" format .

# Compile every example so README snippets can't rot
examples:
    #!/usr/bin/env bash
    set -euo pipefail
    shopt -s nullglob
    for f in examples/*.roc; do echo "== $f"; "{{roc}}" check "$f"; done

ci: check test examples

# Build a release bundle (package repos). Recon confirms the exact command.
bundle:
    "{{roc}}" build --bundle .tar.zst main.roc
