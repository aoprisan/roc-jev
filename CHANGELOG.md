# Changelog

## 0.1.1 — 2026-12-15

- `Response.from_http`: read the message from the `{"detail":{"message":…}}` error body the
  live API sends for a 400 (it previously fell back to the raw body).
- Tests: fixtures captured from the live API (a full response and two error bodies).

## 0.1.0 — 2026-12-15

First version. A pure package for TypeSafe's System One API (Jev): it builds request
bodies and parses responses, and the app sends the HTTP request.

- `Question`: `noul`, `noul_described`, `choice`, `choice_described`, `choice_labels`, `score`.
  Choice labels are derived from the caller's tag union.
- `Request`: model, text or structured state, named questions; `to_json` validates and
  returns named errors.
- `Response`: `parse`, `from_http` (maps HTTP status to `ApiError` with a reason tag and the
  raw body), and typed accessors `noul`, `choice`, `choice_label`, `score`.
- `Decision`: `gate`, `classify`, `score` thresholding to `Pass` / `Fail` / `Unsure`.
- `Mock`: canned bodies and responses with per-question overrides.
- `Model`: `latest`, `preview`, `named`. `Api`: endpoint URLs and headers.
- Examples: `examples/mock.roc` (no platform download) and `examples/triage.roc` (basic-cli 0.28.1).

Built and tested with Roc `nightly-2026-11-30-67e986d`.
