# Phase 01 — roc-jev v0.1

Read `CLAUDE.md` and `.claude/prompts/RECON.md`. Use the typed-decoding level RECON proved works (prefer the highest).

## Goal
A pure Roc package for TypeSafe's System One API (Jev). It **builds request bodies and parses responses**; the app sends HTTP. Same split as roc-redis. My Rust (`typesafe-rs`) and Scala (`typesafe-scala`) SDKs are the design reference — mirror their concepts, not their syntax. Ask me for their paths if you need them.

## Scope v0.1
- `Question` constructors for every question type in the API (Choice, Score, boolean/yes-no — confirm names in RECON), with instructions/criteria fields.
- `Request`: model id, state (string or structured), named questions → JSON body.
- `Response`: parse answers into typed values. Choice → tag union per RECON; Score → number with probability info; booleans → `Bool` plus probability. Unknown labels and malformed JSON are distinct error tags.
- `Model` ids: pinned versions as values (`jev_1_13`, `jev_1_14`), `latest` documented as a moving alias.
- Base URL constants for TypeSafe, plus a note on compatible gateways. Headers helper (Authorization, Content-Type) that takes the key as an argument — the package never reads env vars.
- **Mock**: `Mock.answer` builds a canned `Response` from a question set, so app tests run with no network.
- Thresholding helpers mirroring jev-core: `gate` (bool + min confidence → `[Pass, Fail, Unsure]`), `classify`, `score`. Keep Rank/Explain for v0.2 unless trivial.

## Tests
- JSON round-trip tests using fixtures copied from TypeSafe docs (cite source URL in a comment).
- Error-path tests: unknown label, missing question, wrong type, HTTP-level error body.
- `examples/triage.roc`: support-ticket triage on basic-cli (live call if key set, mock otherwise). Must pass `just examples`.

## Done when
`just ci` green; README has header snippet, 20-line example, and a "Why Roc" paragraph showing the compiler rejecting an unhandled Choice case (include the actual error output). Tag `v0.1.0`, build bundle with `just bundle`, and draft (don't publish) the GitHub release notes + a one-paragraph PR text for the awesome-jev lists and roc-awesome.
