# Drafts for the 0.1.0 release — not published

Nothing here has been posted. The tag is `0.1.0` (no `v`: the version is a URL segment
that Roc resolves). The bundle built from the current source is
`EKdHefhpVEkZt9NZRJtqGPNpiCcQzVALTfS1NGE87s9R.tar.zst`; rebuild with `just bundle` if `src/` changes, because the name is a content hash.

## GitHub release notes

**roc-jev 0.1.0** — typed decisions from TypeSafe's Jev (System One API) for Roc.

```roc
jev: "https://github.com/aoprisan/roc-jev/releases/download/0.1.0/EKdHefhpVEkZt9NZRJtqGPNpiCcQzVALTfS1NGE87s9R.tar.zst",
```

- A choice question takes your tag union; the answer comes back as one of its tags, so the
  compiler checks that every label is handled.
- `noul` (yes/no) and `score` questions, with `Decision.gate` / `classify` / `score` to turn
  probabilities into `Pass` / `Fail` / `Unsure`.
- Pure: no platform dependency. The package builds the body and parses the response; your
  app sends the request. `Mock` gives canned responses for tests.
- Errors are tags: `UnknownLabel`, `MissingAnswer`, `WrongAnswerType`, `ApiError`, …

Not in this version: image (`box`) questions, request compression, retries. Tested against
the mock and a local HTTP stub, not yet against the live API.

Built with Roc `nightly-2026-11-30-67e986d`.

## PR text for awesome-jev

**roc-jev** — a Roc SDK for the System One API. Choice questions are typed as tag unions, so
the compiler rejects code that forgets a label; yes/no and score answers come with
confidence gates. Pure package (bring your own HTTP), with a built-in mock.
https://github.com/aoprisan/roc-jev

## PR text for roc-awesome

- [aoprisan/roc-jev](https://github.com/aoprisan/roc-jev): Client for TypeSafe's Jev (System One API) — typed decisions as tag unions, platform-agnostic
