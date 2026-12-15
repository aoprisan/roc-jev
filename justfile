# Roc project recipes. Pinned compiler lives in .roc-version.
# Subcommands and asset names verified in phase 00 against the pinned nightly (see .claude/prompts/RECON.md).

set dotenv-load := false

roc_dir := justfile_directory() / ".roc"
roc := roc_dir / "roc"
# Packages keep their root module in src/ (community layout); apps may use ./main.roc.
# Extra flags for every compiler call that resolves dependencies, e.g. ROC_FLAGS="--replace-dep OLD NEW"
roc_flags := env("ROC_FLAGS", "")
main := if path_exists(justfile_directory() / "src/main.roc") == "true" { "src/main.roc" } else { "main.roc" }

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
      # Fallback for environments without the gh release commands (asset name verified for Linux x86_64 only).
      asset="roc_nightly-linux_x86_64-${tag#nightly-}.tar.gz"
      if [ "$(uname -s)-$(uname -m)" != "Linux-x86_64" ] || \
         ! curl -fsSL -o "$tmp/$asset" "https://github.com/roc-lang/nightlies/releases/download/$tag/$asset"; then
        echo "Could not download a '$pat' asset for $tag. Assets:" >&2
        gh release view "$tag" -R roc-lang/nightlies --json assets -q '.assets[].name' >&2 || true
        exit 1
      fi
    fi
    tar -xf "$tmp"/* -C "{{roc_dir}}" --strip-components=1
    "{{roc}}" version
    command -v roc-syntax-mcp >/dev/null || npm install -g github:Karakatiza666/roc-syntax-mcp

# Point .roc-version at a new nightly tag, e.g. just bump nightly-2026-12-20-abc1234
bump tag:
    echo "{{tag}}" > .roc-version && just setup && just ci

# Check the root module (and what it imports); before one exists, check every .roc file outside scratch/
check:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -f "{{main}}" ]; then
      "{{roc}}" check "{{main}}"
    else
      find . -type f -name '*.roc' -not -path './.roc/*' -not -path './scratch/*' -print0 | xargs -0 -r -n1 "{{roc}}" check
    fi

test:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -f "{{main}}" ]; then "{{roc}}" test "{{main}}"; else echo "no {{main}} yet: nothing to test"; fi

fmt:
    #!/usr/bin/env bash
    set -euo pipefail
    shopt -s nullglob
    dirs=(); for d in src examples; do [ -d "$d" ] && dirs+=("$d"); done
    "{{roc}}" fmt "${dirs[@]}" *.roc

# Fail if any package or example file is not formatted
fmt-check:
    #!/usr/bin/env bash
    set -euo pipefail
    dirs=(); for d in src examples; do [ -d "$d" ] && dirs+=("$d"); done
    [ ${#dirs[@]} -eq 0 ] || "{{roc}}" fmt --check "${dirs[@]}"

# Compile every example so README snippets can't rot
examples:
    #!/usr/bin/env bash
    set -euo pipefail
    shopt -s nullglob
    for f in examples/*.roc; do
      echo "== $f"
      # ROC_FLAGS (dependency overrides) only applies to examples that declare a platform.
      if grep -q 'platform "' "$f"; then "{{roc}}" check "$f" {{roc_flags}}; else "{{roc}}" check "$f"; fi
    done

ci: fmt-check check test examples

# Build a release bundle (package repos) into dist/<content-hash>.tar.zst
bundle:
    mkdir -p dist
    "{{roc}}" bundle "{{main}}" --output-dir dist
