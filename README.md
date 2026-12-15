# roc-jev

Typed decisions from [TypeSafe](https://typesafe.ai)'s Jev (System One API), for [Roc](https://www.roc-lang.org).

You ask Jev questions about some state — a yes/no, a choice between labels, a score — and
get probabilities back. roc-jev makes the choice a **tag union the compiler checks**: the
tags you write are the labels sent to the API, and the answer comes back as one of those tags.

The package is pure. It builds the request body and parses the response; your app sends
the HTTP request. It has no platform dependency and never reads the environment.

[API documentation](https://aoprisan.github.io/roc-jev/) · [Changelog](CHANGELOG.md) · [Releases](https://github.com/aoprisan/roc-jev/releases)

## Use

```roc
app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
	jev: "https://github.com/aoprisan/roc-jev/releases/download/0.2.0/HiD5aXGkVmzfEMZeib4akqh6cwVge7s6jBg74ucM2zxj.tar.zst",
}
```

A complete program with no network — this is [`examples/mock.roc`](examples/mock.roc), which
runs on Roc's built-in platform with `roc examples/mock.roc`:

```roc
app [] { jev: "../src/main.roc" }

import jev.Decision
import jev.Mock
import jev.Model
import jev.Question
import jev.Request

Kind : [Billing, Bug, Feature]

questions = [
	("kind", Question.choice("What is this ticket about?", [Billing, Bug, Feature])),
	("urgent", Question.noul("Does this need attention today?")),
]

route : Kind -> Str
route = |kind|
	match kind {
		Billing => "finance"
		Bug => "engineering"
		Feature => "product"
	}

main! = |_args| {
	body = Request.new(Model.latest, "I was charged twice. Please help.", questions).to_json()?
	echo!("request: ${body}\n")

	response = Mock.answer_with(questions, [("kind", Choice("Bug")), ("urgent", Noul(0.97))])?
	kind = response.choice("kind")?
	urgent = Decision.gate(response.noul("urgent")?, 0.9)
	echo!("route to ${route(kind.value)}, urgent: ${Str.inspect(urgent)}\n")
	Ok({})
}
```

```text
route to engineering, urgent: Pass
```

For a live call, send `body` with `POST` to `Api.system_one_url` using `Api.headers(api_key)`,
then pass the status and body text to `Response.from_http`.
[`examples/triage.roc`](examples/triage.roc) does this on basic-cli: it calls the API when
`TYPESAFE_API_KEY` is set and answers from the mock otherwise.

## Images

Jev can look at pictures, and a `box` question returns where something is. Attach an image
under a reference string and write that reference where the image belongs:

```roc
questions = [
	("mug", Question.box("the coffee mug in `photo`")),
	("present", Question.noul("Is there a coffee mug in `photo`?")),
]
request =
	Request.new(Model.latest, "", questions)
		.with_state({ photo: "6e1d0b7c-kitchen" })
		.with_image("6e1d0b7c-kitchen", Image.jpg(bytes))
```

Send it with `Api.headers_with_images(api_key)`, then read `response.box("mug")`: `top`,
`bottom`, `left` and `right` as fractions of the image's height and width. A box answer is
always a box, even when the target is absent, so ask a `noul` alongside as above.
[`examples/locate.roc`](examples/locate.roc) is a complete program.

Images are experimental in the API: TypeSafe says the format, answers and limits can change
between releases. The API takes PNG or JPEG, 280 to 1568 pixels on each side.

## Why Roc

A model's answer is a string until something checks it. Here the check is the compiler.
`response.choice("kind")` returns a value of your union, so every `match` on it must
handle every label you offered Jev. Delete the `Feature` branch above and `roc check` refuses:

```text
── ✗ non exhaustive match ─────────────────────────────── examples/mock.roc:19:2

This match expression doesn't cover all possible cases.

match kind {
^^^^^

The value being matched on has type:
        Kind

Missing patterns:
        Feature

Hint: Add branches to handle these cases, or use _ to match anything.
```

Add a label to the question later and the same error points at every place that has to
decide what to do with it. A label Jev returns that is not in your union is not a crash
either: it is `Err(UnknownLabel(label))`, a case you handle like any other.

## Modules

| Module | What it does |
|---|---|
| `Question` | `noul` (yes/no), `choice` (tags or raw labels, with optional descriptions), `score` (ordered levels), `box` (locate in an image) |
| `Request` | model + state (text or any JSON-encodable value) + named questions + images → validated JSON body |
| `Image` | a PNG or JPEG from file bytes or from base64 |
| `Response` | parse a body or an HTTP status + body; read answers with `noul`, `choice`, `choice_label`, `score`, `box` |
| `Decision` | `gate`, `classify`, `score`: turn probabilities into `Pass` / `Fail` / `Unsure` at the confidence you require |
| `Mock` | canned response bodies and parsed responses, with per-question overrides |
| `Model` | `latest`, `preview`, `named("…")` |
| `Api` | endpoint URLs and request headers, including the images opt-in |

Errors are tags, not strings: `MalformedJson`, `MissingAnswer`, `WrongAnswerType`,
`IncompleteAnswer`, `UnknownLabel`, `ApiError({ status, reason, message, body })`, and
request problems such as `NoQuestions` or `DuplicateLabel`.

## What this version does not cover

- Multipart image upload. Images are base64-encoded into the JSON body, which makes them
  about a third larger; the body limit is 32 MiB.
- Request compression; bodies are plain JSON.
- Retries and rate-limit backoff — that is the app's job, since the package has no effects.
- Pinned model constants. Only the aliases `jev-latest` and `jev-preview` are confirmed in
  TypeSafe's SDKs; use `Model.named` with an id from `GET /v1/models` to pin one.
- Gateways (OpenRouter, Runware, …) are untested. `Api.system_one_url_at(base)` and
  `Model.named` are the hooks for them.

The wire format was taken from TypeSafe's official Python SDK
([typesafe-ai/typesafe-sdk-python](https://github.com/typesafe-ai/typesafe-sdk-python) at
`023fdc9`), whose models are generated from the API's OpenAPI schema, and checked against the
live API on 2026-12-15 (`jev-latest`, which answered as `jev-1.14.0`): request bodies built by the
package were accepted for every question type, and the responses and error bodies parse. Those
responses are now test fixtures. Image requests and `box` answers were checked the same way.

## Develop

```bash
just setup
```

```bash
just ci
```

`just setup` installs the Roc nightly pinned in `.roc-version` into `./.roc`. `just ci` runs the
format check, `roc check`, the `expect` tests and compiles every example. `just bundle` writes
`dist/<hash>.tar.zst`.

## License

[MIT](LICENSE)
