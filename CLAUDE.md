# roc-jev

Part of a three-repo set: `roc-jev` (package), `roc-modbus` (package), `roc-battery-demo` (app).
Phase prompts live in `.claude/prompts/`. `.claude/prompts/RECON.md` (written by phase 00) holds verified facts — read it before anything else and trust it over your own memory.

## Roc version — the most important rule

- Target **Roc 0.1.x on the new Zig compiler**. The exact nightly is in `.roc-version`; `just setup` installs it.
- Your training data mixes the OLD compiler (`\x ->` lambdas, `when … is`, backpassing `<-`, `Task`, `Bool.true`) with the NEW one (`|x|` lambdas, `match`, `?` suffix, static dispatch `list.map(f)`, parens-and-commas calls, `Bool.True`, `!` effectful functions). **Write only new syntax. Never trust memory of syntax.**
- Sources of truth, in order:
  1. `roc check` / `roc test` output on the pinned compiler
  2. the `roc-syntax` MCP server (`.mcp.json`) — use `search_roc_syntax` before writing an unfamiliar construct
  3. upstream `test/echo/all_syntax_test.roc`, `docs/langref`, https://roc-lang.org/llms.txt
- If a construct fails twice, stop guessing: look it up via MCP, then write a 5-line scratch file that isolates it.

## Loop

After every edit to a `.roc` file: `just check`. Before declaring a step done: `just ci`. Do not batch up many edits before checking — compiler errors compound.

## Package rules (roc-jev, roc-modbus)

- Pure. No platform in the package header, no effects. The app supplies I/O (follow the roc-redis "platform-agnostic" pattern: package builds requests / parses responses; app moves bytes).
- Public API is small and documented; every exposed function has an `expect` test.
- Errors are tag unions with meaningful names, never strings or magic numbers.
- Test vectors come from specs or reference implementations, cited in a comment.

## Secrets and safety

- Jev API key only from `TYPESAFE_API_KEY`. Never write it to a file, log, or test fixture. Tests use mock mode.
- `roc-battery-demo` talks to the bundled simulator only. No code path for real device addresses beyond localhost. This is a demo, not control software.

## Style

- Small modules, one concept each. Names follow upstream Roc conventions (snake_case functions, PascalCase types/tags) — confirm via MCP if unsure.
- Commit after each green `just ci` with a message saying what changed and why.
- Keep `CHANGELOG.md` and `README.md` current; README must show a copy-pasteable app header and a minimal example that compiles (verified by `just examples`).
