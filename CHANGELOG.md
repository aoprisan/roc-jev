# Changelog

## 0.2.0 — 2026-12-15

Image support. The API calls images and box questions experimental.

- `Image`: `png`, `jpg` (from file bytes), `png_base64`, `jpg_base64`.
- `Request.with_image(reference, image)` and `Request.uses_images`. `to_json` writes the
  `assets` map and gains the errors `BlankImageReference`, `DuplicateImage`, `UnusedImage`
  and `BoxWithoutImage`.
- `Question.box`, and `Response.box` returning the four edges and an optional confidence.
- `Api.headers_with_images`: adds the `TypeSafe-Danger-Zone-Images: true` opt-in.
- `Mock` answers box questions and accepts a `Box(edges)` override.
- A `null` confidence in a response no longer fails the whole parse.
- Example: `examples/locate.roc`.

Breaking, for code that matches exhaustively: `Question.shape` can now return `Box`, and
`Request.to_json` has four more error tags.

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
