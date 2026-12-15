# Phase 00 — Recon (run once, before writing any library code)

You are verifying assumptions for three Roc projects: `roc-jev`, `roc-modbus`, `roc-battery-demo`. Read `CLAUDE.md` first. Do not build the libraries in this phase. Write findings to `.claude/prompts/RECON.md`; later phases treat it as ground truth.

## 1. Toolchain
- Run `just setup`. If the asset pattern fails, fix the `case` block in the justfile from the listed asset names.
- Run `./.roc/roc --help`. Record the exact subcommands for check, test, format, build, and package bundling. Fix the `fmt`, `test`, `bundle` recipes in the justfile to match.
- Check whether a newer nightly than `.roc-version` exists (`gh release list -R roc-lang/nightlies -L 5`) and whether 0.1.1 is out. Recommend a pin; don't change it without telling me.

## 2. Platform capabilities (blockers)
Find the latest basic-cli release compatible with the pinned compiler. Record its exact app-header URL. Then answer with evidence (module names, function signatures, a compiling 10-line example in `scratch/`):
- **HTTPS client with TLS?** Needed by roc-jev's example and the demo. If absent, list alternatives (other platforms in roc-start-registry, or a minimal Rust platform) and stop flagging it as a blocker.
- **TCP client sockets with timed reads?** Needed for Modbus TCP in the demo.
- **Env vars** (for `TYPESAFE_API_KEY`) and a monotonic clock / sleep.

## 3. The typed-decoding question (decides roc-jev's selling point)
Jev Choice questions return one of N string labels plus probabilities. The goal is that users get a **tag union**, e.g. `[Billing, Bug, Feature]`, checked by the compiler.
Prototype in `scratch/choice.roc`, in increasing order of preference:
  a. hand-written `Str -> Result [..] [UnknownLabel Str]` per question (baseline, always works)
  b. a single declaration that yields both the label list sent to the API and the decoder (e.g. a list of `(Str, tag)` pairs, or a record) — no duplication
  c. anything the new compiler offers beyond that (compile-time evaluation, Encode/Decode abilities or their successor, structural tricks)
Report which levels compile, with code. This decides whether roc-jev is pitched as "typed decisions" or as a thin client.

## 4. Prior art (so we don't duplicate)
Search GitHub (`gh search repos`, `gh search code --language roc`), roc-awesome, imclerran/roc-start-registry (`packages.csv`, `platforms.csv`), and the Roc Zulip export for: modbus, mqtt, iec104, jev, typesafe, binary/bytes parsing helpers, crc. Also check how roc-redis structures its platform-agnostic API — copy that shape.

## 5. Jev API facts
From TypeSafe docs and, if I give you the path, my `typesafe-rs` repo: request/response JSON shapes for all question types, model IDs (jev-1.13, jev-1.14, jev-latest alias behaviour), error format, rate limits. Note which base URLs are compatible (api.typesafe.ai, OpenRouter, Runware). Don't call the live API unless `TYPESAFE_API_KEY` is set, and then only one minimal request.

## Output
`RECON.md` with sections 1–5, each ending in **GO / ADJUST / BLOCKER** and one line of why. Then stop and summarise the blockers for me.
