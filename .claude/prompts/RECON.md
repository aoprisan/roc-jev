# RECON — verified facts (phase 00)

Written 2026-12-15 against `nightly-2026-11-30-67e986d` on Linux x86_64. Everything here was
run or read from a primary source unless marked **UNVERIFIED**. Scratch files are in `scratch/`.

Verdicts: 1 ADJUST · 2 GO · 3 GO · 4 GO · 5 ADJUST. No blockers.

## 1. Toolchain

**Compiler.** `./.roc/roc version` → `Roc compiler version nightly-2026-11-30-67e986d`.
Nightly assets are named `roc_nightly-<os>_<arch>-<tag without "nightly-">.tar.gz`
(verified for `linux_x86_64` only); the justfile's `*linux*x86_64*` pattern matches.

**Subcommands on the pinned nightly** (from `roc --help` and each `roc <cmd> --help`):

| Job | Command | Notes |
|---|---|---|
| check | `roc check [FILE]` | default `main.roc`; follows imports |
| test | `roc test [FILE]` | runs top-level `expect`s in the module, its imports and path deps; `--verbose` lists each |
| format | `roc fmt [DIR_OR_FILES]`, `roc fmt --check` | `roc format` does **not** exist. Indents with tabs |
| run | `roc FILE` or `roc run FILE` | headerless files get the built-in Echo platform (`echo!`) |
| build | `roc build FILE --output=PATH` | default `--opt=speed` |
| bundle | `roc bundle [FILES] --output-dir DIR` | writes `<content-hash>.tar.zst`; DIR must exist. No `roc build --bundle` |
| docs | `roc docs FILE` | writes `./generated-docs` |
| semver | `roc bump FILE --old <previous release>` | reports MAJOR/MINOR/PATCH |
| deps | `roc deps`, `--replace-dep OLD NEW` | swap a dependency for one invocation |

**justfile fixed** to match: `fmt` uses `roc fmt`; `bundle` uses `roc bundle … --output-dir dist`;
`check`/`test`/`bundle` use `src/main.roc` when it exists, else `main.roc`; `check` skips `scratch/`
(one file there fails on purpose); `setup` falls back to a direct download when `gh release` is unavailable.
`just ci` passes (vacuously — no package code yet).

**Package layout to use in phase 01** (smoke-tested: check, test, example, bundle, docs all work):

```text
src/main.roc        package [Mod, …] {}   — no platform, no `roc:` pin
src/Mod.roc         one type module per file: `Mod :: [].{ … }` or `Mod := …`, `expect`s alongside
examples/x.roc      app [] { pkg: "../src/main.roc" }   (headerless-platform apps run with no download)
```

Release tags are semver **without** a `v` (`0.1.0`, not `v0.1.0`): the version is a URL segment that Roc
resolves, and `roc-lang/release-package` rejects `v…`. Phase 01's "tag `v0.1.0`" should be `0.1.0`.

**Pin.** Roc `0.1.0` is the latest release; there is no `0.1.1`. Newest nightly is
`nightly-2026-12-15-ab2d50c`; all scratch files also pass on it (basic-cli 0.28.1 emits one new warning
there). basic-cli's own CI and roc-start-registry's `verified-nightly` are on `nightly-2026-11-13-03dce41`.
Recommendation: **keep the current pin** — nothing newer is needed, and CI already tests latest.

**CI.** `roc-lang/setup-roc@v0.4.0` accepts `version: nightly` + `nightly-tag:` as the workflow uses them
(read from the action's `action.yml`). The workflow has not been run yet.

**Cloud-session caveat.** In Claude Code cloud sessions `roc` cannot download packages (it ignores the
proxy). Workaround used here: `curl` the bundle, serve it with `python3 -m http.server --bind 127.0.0.1`,
and pass `--replace-dep <https url> http://127.0.0.1:<port>/<hash>.tar.zst`. Not needed on a normal machine.

**ADJUST** — toolchain works; justfile recipes and the tag format needed correcting.

## 2. Platform capabilities

Latest basic-cli verified with the pinned compiler: **0.28.1** (a `0.29.0` tag exists; its bundle URL
could not be read from here and basic-cli's own examples still use 0.28.1).

```roc
app [main!] {
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
}
```

The `http` package (types `Request`, `Response`) is only needed by apps that send HTTP.

- **HTTPS client: yes.** `scratch/https.roc` type-checks. `Http.send! : Request, SendOptions => Try(Response, [Interrupted, InvalidUrl(Url.ParseErr), HttpErr(TransportErr)])`;
  build with `Request.from_method(POST).with_uri(..).add_header(k, v).with_body(List(U8)).with_timeout(TimeoutMilliseconds(n))`;
  read with `Response.status` / `Response.body`. Also `Http.send_json!`, `Http.decode_json_response`.
  TLS is `hyper-rustls` + `rustls` (ring) with bundled `webpki-roots` (basic-cli `Cargo.toml`).
  A live HTTPS round trip was **not** verified: this container has no direct network, so the run ended in
  `HttpErr(Other("client error (Connect)"))`.
- **Env vars: yes.** `Env.var_str!("TYPESAFE_API_KEY") : Try(Str, [VarNotFound(OsStr), EnvErr(IOErr), InvalidStr(U64)])`.
- **Monotonic clock / sleep: yes.** `Monotonic.now!()`, `later.since(earlier) : Duration`, `Sleep.millis!(U64)`.

**GO** — every capability roc-jev's examples need exists in basic-cli 0.28.1.

## 3. Typed decoding

All three levels compile and pass (`scratch/choice.roc`, 11 `expect`s; `just`-independent:
`./.roc/roc test scratch/choice.roc`).

- **a. Hand-written** `Str -> Try(Ticket, [UnknownLabel(Str)])` — works.
- **b. One declaration** `List((Str, tag))` giving both labels and decoder — works; needed when labels
  are not valid tag names (lowercase, spaces).
- **c. Derived codecs, no label strings at all** — works. A payload-free tag encodes to its name as a
  JSON string and parses back, so:

```roc
labels : List(a) -> List(Str) where [a.Json.Encodable([])]
labels = |tags| tags.map(|tag| Json.to_str(tag).drop_prefix("\"").drop_suffix("\""))

decode_label : Str -> Try(a, [UnknownLabel(Str)]) where [a.Json.Parseable([InvalidJson(Str)])]
decode_label = |label| {
	parsed : Try(a, [InvalidJson(Str)])
	parsed = Json.parse(Json.to_str(label))
	parsed.map_err(|_| UnknownLabel(label))
}
```

  Stronger still: a whole response body parses with `Json.parse` straight into a record whose field is
  the user's union (`{ choice ?: [Billing, Bug, Feature], … }`); an unknown label is a parse error.
  The same code works from inside a pure package (smoke-tested as `Choice.labels` / `Choice.decode`).

Limits of level c: labels must be UpperCamelCase tag names (fine — the caller chooses Jev's labels);
the label list passed to `labels` is not checked for covering every tag of the union; and the derived
error is the single `InvalidJson(Str)`, so "unknown label" vs "malformed JSON" must be told apart by
decoding in two steps (parse to `Str` first, then `decode_label`).

Compiler output for a forgotten case (`scratch/choice_missing_case.roc`, kept failing on purpose):

```text
── ✗ non exhaustive match ────────────────── scratch/choice_missing_case.roc:6:2

This match expression doesn't cover all possible cases.

match ticket {
^^^^^

The value being matched on has type:
        Ticket

Missing patterns:
        Feature
```

**GO** — pitch roc-jev as "typed decisions": level c, with level b as the escape hatch.

## 4. Prior art

Searched `imclerran/roc-start-registry` (`packages.csv`, `platforms.csv`), roc-awesome, the community
`hellogumbo/awesome-jev` list, and the web. GitHub code search and the Zulip export were not reachable
from this session, so "none found" is not exhaustive.

- **Jev / TypeSafe for Roc: none found.** Nearest is `imclerran/roc-ai` (LLM client, old compiler, unmigrated).
- **roc-redis shape to copy** (`jaredramirez/roc-redis` @ cdaa573): the package has no platform; the app
  builds a `ByteIo.new({ read!: |max_bytes| …, write_all!: |bytes| … })` from `Tcp.Connection` and hands
  it in; typed command constructors, explicit transport/server/decoder error tags, examples for basic-cli
  and basic-webserver outside the package. For roc-jev (one request, one response) the simpler split is
  enough: package returns a body `Str`/`List(U8)` + headers and parses the response body.

**GO** — nothing to duplicate.

## 5. Jev API facts

Source: the official SDKs, read from clones — `typesafe-ai/typesafe-sdk-python` @ 023fdc9 (v0.7.6) and
`typesafe-ai/typesafe-sdk-js` @ 23cd91b. The Python models
(`src/typesafe_sdk/_schemas/models.py`) are generated from `https://api.typesafe.ai/openapi.json`.
`typesafe.ai`, `docs.typesafe.ai`, `openrouter.ai` and `runware.ai` are blocked in this session, so the
docs themselves were not read. No live API call was made (`TYPESAFE_API_KEY` is not set).

**Endpoint.** `POST https://api.typesafe.ai/v1/systemone`; `GET /v1/models` lists models.
Headers: `Authorization: Bearer <key>`, `Content-Type: application/json`, `Accept: application/json`.
Response carries `x-typesafe-request-id`. The SDKs zstd-compress bodies ≥ 1 KiB by default; plain JSON is accepted.

**Request.**

```json
{ "model": "jev-latest",
  "state": "<string | object | array>",
  "questions": { "<name>": { "type": "…", "instructions": "…", "criteria": … } } }
```

`questions` is a map (≥ 1 entry), not a list. `instructions` is optional everywhere. Question types:

| `type` | `criteria` | Answer |
|---|---|---|
| `noul` (yes/no) | optional `{"true": …, "false": …}` | `{"type":"noul","noul":0.98}` — probability of yes, **no boolean field** |
| `choice` | required map `label → description or null`; the keys are the labels | `{"type":"choice","choice":"angry","confidence":0.9,"probabilities":{"angry":0.8,…}}` |
| `score` | required ordered list; index = score, from 0 | `{"type":"score","score":1.7,"confidence":0.9,"legend":{"0":"…"},"probabilities":{"0":0.1,…}}` — `score` is a float |
| `box` (image, experimental) | — | `{"type":"box","box":{"top":…,"bottom":…,"left":…,"right":…},"confidence":…}` |

There is **no Rank or Explain** type, and the boolean type is named `noul`.

**Response.** `{ "model": "<resolved name, may differ from the alias sent>", "answers": { "<name>": <answer> }, "usage": { "input_tokens": 120, "output_tokens": 12 } }`.
The SDKs ignore unknown answer types and extra fields; roc-jev should too.

**This shape fits the derived JSON codecs** (`scratch/wire.roc`, passes): one record with optional
fields (`noul ?: F64, choice ?: label, score ?: F64, confidence ?: F64, probabilities ?: Dict(Str, F64)`)
inside `Dict(Str, _)` decodes every answer type, ignores `type` and unknown fields, and types `choice`
as the caller's union. `Json.to_str` of a record holding `Dict`s produces a valid request body; `type`
is usable as a record field name.

**Live check (2026-12-15, after 0.1.0).** `GET /v1/models` lists only `jev-latest` and `jev-preview`;
both answered as `jev-1.14.0`. Bodies built by roc-jev were accepted for noul, choice (tag labels, raw
labels with spaces, null and described criteria) and score, with text and structured state. A 400 body is
`{"detail":{"error_type":"api_usage_error","message":"…"}}`; 422 `loc` entries mix strings and numbers.

**Images (added in 0.2.0, verified live 2026-12-15).** Source: https://docs.typesafe.ai/images.md and
`/primitives/box.md` (the docs host is now reachable). Images go in a top-level `assets` map,
`reference → {"type":"image","format":"png|jpg","data_base64":…}`; the reference string is written in the
state, instructions or criteria. Requests with an image or a `box` question need the header
`TypeSafe-Danger-Zone-Images: true`, otherwise 400. Every asset must be referenced. Limits: 280–1568 px
per side, 16 MiB per file, 32 MiB body. Multipart upload exists (`part` instead of `data_base64`) and is
not implemented. A box answer is `{"type":"box","box":{top,bottom,left,right},"confidence":…}`.

**Models.** `jev-latest` (default) and `jev-preview` are confirmed aliases. **UNVERIFIED:** the concrete
IDs `jev-1.13` / `jev-1.14` and what the aliases currently resolve to — they appear in neither SDK.
Do not hard-code them as known-good; read `GET /v1/models` or the response's `model` field.

**Errors.** 400 bad request · 401 auth · 403 permission · 404 · 422 validation · 429 rate limit · 5xx.
422 body is FastAPI-style `{"detail":[{"loc":["body","state"],"msg":"Field required","type":"missing"}]}`.
Other error bodies have no schema (**UNVERIFIED**; the SDK probes `error`, `error.message`, `message`,
`detail`) — keep the raw body in the error tag. 429 carries `retry-after-ms` or `retry-after`.
Rate-limit numbers and pricing: **UNVERIFIED**.

**Gateways — all UNVERIFIED** (search summaries only): OpenRouter reportedly
`POST https://openrouter.ai/api/v1/systemone` with model `typesafe/jev-1.13`; Runware reportedly
`/v1/decisions` with `typesafe:jev@1.14`. Same body reported for both. Send uncompressed JSON to gateways.

**Reference SDKs.** Only Python and JS/TS are official. `typesafe-rs`, `typesafe-scala` and `jev-core`
named in the phase prompts were not found as official projects — ask for their paths before mirroring them.

**ADJUST** — phase 01 scope must follow the real API: `noul` (probability, thresholded by `gate`) /
`choice` / `score` (ordered levels, float result); drop Rank/Explain; treat `jev_1_13`/`jev_1_14`
constants and gateway URLs as unconfirmed until the docs or `/v1/models` are read.
