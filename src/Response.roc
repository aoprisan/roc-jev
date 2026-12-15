import Internal/Confidence as Confidence
import Internal/Label as Label

# One record covers every answer type: fields a given type lacks are optional.
# The decoder ignores fields it does not name, so new response fields are harmless.
RawAnswer : {
	type : Str,
	noul ?: F64,
	choice ?: Str,
	score ?: F64,
	confidence ?: Confidence,
	probabilities ?: Dict(Str, F64),
	box ?: { top : F64, bottom : F64, left : F64, right : F64 },
}

## A parsed System One response. Read each answer by the name you gave its
## question, with the method matching the question's type.
##
## Wire shape follows `SystemOneResponse` and the `*Answer` schemas in
## typesafe-ai/typesafe-sdk-python @ 023fdc9,
## `src/typesafe_sdk/_schemas/models.py` (generated from
## https://api.typesafe.ai/openapi.json).
Response :: {
	model : Str,
	answers : Dict(Str, RawAnswer),
	usage ?: { input_tokens : U64, output_tokens : U64 },
}.{

	# Derived from the backing record; used by [Response.parse].
	parser_for : _

	## Parse the body of a successful (2xx) response.
	parse : Str -> Try(Response, [MalformedJson(Str)])
	parse = |body| {
		parsed : Try(Response, [InvalidJson(Str)])
		parsed = Json.parse(body)
		match parsed {
			Ok(raw) => Ok(raw)
			Err(InvalidJson(problem)) => Err(MalformedJson(problem))
		}
	}

	## Turn an HTTP status and body into a response or a named API error.
	## The error keeps the raw body, because only the 422 body has a
	## documented format.
	##
	## ```roc
	## Response.from_http(Response.status(http_response), body_text)
	## ```
	from_http : U16,
	Str -> Try(
		Response,
		[
			MalformedJson(Str),
			ApiError(
				{
					status : U16,
					reason : [BadRequest, Unauthorized, Forbidden, NotFound, InvalidRequest, RateLimited, ServerError, UnexpectedStatus],
					message : Str,
					body : Str,
				},
			),
		],
	)
	from_http = |status, body| {
		if status >= 200 and status < 300 {
			return Response.parse(body)
		}

		reason =
			if status == 400 {
				BadRequest
			} else if status == 401 {
				Unauthorized
			} else if status == 403 {
				Forbidden
			} else if status == 404 {
				NotFound
			} else if status == 422 {
				InvalidRequest
			} else if status == 429 {
				RateLimited
			} else if status >= 500 {
				ServerError
			} else {
				UnexpectedStatus
			}

		Err(ApiError({ status: status, reason: reason, message: error_message(body), body: body }))
	}

	## The concrete model that answered. It can differ from the alias sent.
	model : Response -> Str
	model = |response| response.model

	## The names of all answers, in response order.
	names : Response -> List(Str)
	names = |response| response.answers.to_list().map(|entry| entry.0)

	## Token counts, when the response reports them.
	usage : Response -> Try({ input_tokens : U64, output_tokens : U64 }, [NoUsage])
	usage = |response|
		match response.?usage {
			Ok(counts) => Ok(counts)
			Err(MissingField) => Err(NoUsage)
		}

	## The answer to a noul (yes/no) question: Jev's probability of "yes",
	## and `value`, which is `True` when that probability is at least 0.5.
	## Use `Decision.gate` to demand more confidence than that.
	noul : Response,
	Str -> Try(
		{ value : Bool, probability : F64 },
		[MissingAnswer(Str), WrongAnswerType({ name : Str, expected : Str, actual : Str }), IncompleteAnswer(Str)],
	)
	noul = |response, name| {
		raw = find(response, name, "noul")?
		probability = raw.?noul ? |_| IncompleteAnswer(name)
		Ok({ value: probability >= 0.5, probability: probability })
	}

	## The answer to a choice question, as a tag of the union you expect.
	## The annotation at the call site picks the union:
	##
	## ```roc
	## kind : { value : [Billing, Bug, Feature], confidence : F64, probabilities : Dict(Str, F64) }
	## kind = response.choice("kind")?
	## ```
	##
	## A label that is not a tag of that union is `UnknownLabel`.
	## `probabilities` is keyed by label.
	choice : Response,
	Str -> Try(
		{ value : a, confidence : F64, probabilities : Dict(Str, F64) },
		[MissingAnswer(Str), WrongAnswerType({ name : Str, expected : Str, actual : Str }), IncompleteAnswer(Str), UnknownLabel(Str)],
	)
		where [a.Json.Parseable([InvalidJson(Str)])]
	choice = |response, name| {
		answer = Response.choice_label(response, name)?
		tag = Label.to_tag(answer.value)?
		Ok({ value: tag, confidence: answer.confidence, probabilities: answer.probabilities })
	}

	## The answer to a choice question as the raw label string, for labels
	## that are not tag names (see `Question.choice_labels`).
	choice_label : Response,
	Str -> Try(
		{ value : Str, confidence : F64, probabilities : Dict(Str, F64) },
		[MissingAnswer(Str), WrongAnswerType({ name : Str, expected : Str, actual : Str }), IncompleteAnswer(Str)],
	)
	choice_label = |response, name| {
		raw = find(response, name, "choice")?
		label = raw.?choice ? |_| IncompleteAnswer(name)
		reported = raw.?confidence ? |_| IncompleteAnswer(name)
		confidence = reported.to_try() ? |_| IncompleteAnswer(name)
		Ok({ value: label, confidence: confidence, probabilities: raw.?probabilities ?? Dict.empty() })
	}

	## The answer to a score question. `value` is the probability-weighted
	## mean level, so it can fall between levels; `probabilities` holds one
	## entry per level, starting at level 0.
	score : Response,
	Str -> Try(
		{ value : F64, confidence : F64, probabilities : List(F64) },
		[MissingAnswer(Str), WrongAnswerType({ name : Str, expected : Str, actual : Str }), IncompleteAnswer(Str)],
	)
	score = |response, name| {
		raw = find(response, name, "score")?
		value = raw.?score ? |_| IncompleteAnswer(name)
		reported = raw.?confidence ? |_| IncompleteAnswer(name)
		confidence = reported.to_try() ? |_| IncompleteAnswer(name)
		by_level = raw.?probabilities ?? Dict.empty()
		var $levels = []
		for level in 0..<by_level.len() {
			$levels = $levels.append(by_level.get(level.to_str()) ?? 0.0)
		}
		Ok({ value: value, confidence: confidence, probabilities: $levels })
	}

	## The answer to a box question: the edges of the smallest rectangle
	## around the target, each a fraction from 0 to 1 measured from the
	## image's top-left corner. Multiply `left` and `right` by the width in
	## pixels, `top` and `bottom` by the height.
	##
	## A box answer is always a box, even when the target is absent.
	## `confidence` is `Err(NotReported)` when the model gives none.
	box : Response,
	Str -> Try(
		{ top : F64, bottom : F64, left : F64, right : F64, confidence : Try(F64, [NotReported]) },
		[MissingAnswer(Str), WrongAnswerType({ name : Str, expected : Str, actual : Str }), IncompleteAnswer(Str)],
	)
	box = |response, name| {
		raw = find(response, name, "box")?
		edges = raw.?box ? |_| IncompleteAnswer(name)
		confidence = match raw.?confidence {
			Ok(reported) => reported.to_try()
			Err(MissingField) => Err(NotReported)
		}
		Ok({ top: edges.top, bottom: edges.bottom, left: edges.left, right: edges.right, confidence: confidence })
	}
}

find : Response, Str, Str -> Try(RawAnswer, [MissingAnswer(Str), WrongAnswerType({ name : Str, expected : Str, actual : Str })])
find = |response, name, expected|
	match response.answers.get(name) {
		Err(KeyNotFound) => Err(MissingAnswer(name))
		Ok(raw) =>
			if raw.type == expected {
				Ok(raw)
			} else {
				Err(WrongAnswerType({ name: name, expected: expected, actual: raw.type }))
			}
	}

# Best-effort human-readable message from an error body. The 422 shape is
# documented and `detail.message` is what the live API sent for a 400 on
# 2026-12-15; the rest are the shapes the official SDK probes for
# (`extract_message` in typesafe-sdk-python @ 023fdc9). Falls back to the body.
error_message : Str -> Str
error_message = |body| {
	validation : Try({ detail : List({ msg : Str }) }, [InvalidJson(Str)])
	validation = Json.parse(body)
	nested : Try({ error : { message : Str } }, [InvalidJson(Str)])
	nested = Json.parse(body)
	flat_error : Try({ error : Str }, [InvalidJson(Str)])
	flat_error = Json.parse(body)
	message : Try({ message : Str }, [InvalidJson(Str)])
	message = Json.parse(body)
	detail : Try({ detail : Str }, [InvalidJson(Str)])
	detail = Json.parse(body)
	nested_detail : Try({ detail : { message : Str } }, [InvalidJson(Str)])
	nested_detail = Json.parse(body)

	match validation {
		Ok(found) => Str.join_with(found.detail.map(|item| item.msg), "; ")
		Err(_) =>
			match nested {
				Ok(found) => found.error.message
				Err(_) =>
					match flat_error {
						Ok(found) => found.error
						Err(_) =>
							match message {
								Ok(found) => found.message
								Err(_) =>
									match detail {
										Ok(found) => found.detail
										Err(_) =>
											match nested_detail {
												Ok(found) => found.detail.message
												Err(_) => body
											}
									}
							}
					}
			}
	}
}

# Fixture: assembled from the per-field examples of NoulAnswer, ChoiceAnswer,
# ScoreAnswer and Usage in models.py @ 023fdc9, with tag-name labels.
sample : Str
sample =
	"{\"model\":\"jev-1.13.0\",\"answers\":{\"billing\":{\"type\":\"noul\",\"noul\":0.98},\"tone\":{\"type\":\"choice\",\"choice\":\"Angry\",\"confidence\":0.9,\"probabilities\":{\"Angry\":0.8,\"Calm\":0.1,\"Excited\":0.1}},\"urgency\":{\"type\":\"score\",\"score\":1.7,\"confidence\":0.9,\"legend\":{\"0\":\"Can wait\",\"1\":\"Needs attention this week\",\"2\":\"Needs attention today\"},\"probabilities\":{\"0\":0.1,\"1\":0.1,\"2\":0.8}}},\"usage\":{\"input_tokens\":120,\"output_tokens\":12}}"

parsed_sample : Try(Response, [MalformedJson(Str)])
parsed_sample = Response.parse(sample)

Tone : [Angry, Calm, Excited]

tone_of : Response -> Try(Tone, _)
tone_of = |response| {
	answer = response.choice("tone")?
	Ok(answer.value)
}

expect parsed_sample.map_ok(|r| r.model()) == Ok("jev-1.13.0")
expect parsed_sample.map_ok(|r| r.names()) == Ok(["billing", "tone", "urgency"])
expect parsed_sample.map_ok(|r| r.usage()) == Ok(Ok({ input_tokens: 120, output_tokens: 12 }))
expect parsed_sample.map_ok(|r| r.noul("billing")) == Ok(Ok({ value: True, probability: 0.98 }))
expect parsed_sample.map_ok(tone_of) == Ok(Ok(Angry))
expect parsed_sample.map_ok(|r| r.choice_label("tone").map_ok(|a| (a.value, a.confidence, a.probabilities.get("Calm")))) == Ok(Ok(("Angry", 0.9, Ok(0.1))))
expect parsed_sample.map_ok(|r| r.score("urgency")) == Ok(Ok({ value: 1.7, confidence: 0.9, probabilities: [0.1, 0.1, 0.8] }))

# Error paths: missing question, wrong type, unknown label, malformed JSON.
expect parsed_sample.map_ok(|r| r.noul("nope")) == Ok(Err(MissingAnswer("nope")))
expect parsed_sample.map_ok(|r| r.noul("tone")) == Ok(Err(WrongAnswerType({ name: "tone", expected: "noul", actual: "choice" })))
expect parsed_sample.map_ok(|r| r.score("billing").is_err()) == Ok(True)

narrow_tone : Response -> Try([Calm, Excited], _)
narrow_tone = |response| {
	answer = response.choice("tone")?
	Ok(answer.value)
}
expect parsed_sample.map_ok(narrow_tone) == Ok(Err(UnknownLabel("Angry")))

expect Response.parse("not json").is_err()
expect Response.parse("{\"answers\":{}}").map_ok(|r| r.model()) == Err(MalformedJson("Missing field: model"))
expect Response.parse("{\"model\":\"m\",\"answers\":{\"a\":{\"type\":\"noul\"}}}").map_ok(|r| r.noul("a")) == Ok(Err(IncompleteAnswer("a")))
expect Response.parse("{\"model\":\"m\",\"answers\":{}}").map_ok(|r| r.usage()) == Ok(Err(NoUsage))

# Fixture: the Box response example at https://docs.typesafe.ai/primitives/box.md.
boxed : Try(Response, [MalformedJson(Str)])
boxed = Response.parse("{\"model\":\"jev-1.14.0\",\"answers\":{\"mug\":{\"type\":\"box\",\"box\":{\"top\":0.25,\"bottom\":0.82,\"left\":0.44,\"right\":0.84},\"confidence\":0.92}},\"usage\":{\"input_tokens\":290,\"output_tokens\":21}}")

expect boxed.map_ok(|r| r.box("mug")) == Ok(Ok({ top: 0.25, bottom: 0.82, left: 0.44, right: 0.84, confidence: Ok(0.92) }))
expect boxed.map_ok(|r| r.noul("mug")) == Ok(Err(WrongAnswerType({ name: "mug", expected: "noul", actual: "box" })))
expect parsed_sample.map_ok(|r| r.box("tone").is_err()) == Ok(True)

# Fixture: a response from the live API (jev-latest, 2026-12-15) to a request
# built by this package with one PNG: a red square at left 0.25-0.5, top
# 0.5-0.75, and a blue circle.
live_boxes : Try(Response, [MalformedJson(Str)])
live_boxes = Response.parse("{\"model\":\"jev-1.14.0\",\"answers\":{\"square\":{\"type\":\"box\",\"box\":{\"top\":0.48,\"bottom\":0.74,\"left\":0.25,\"right\":0.52},\"confidence\":0.68},\"circle\":{\"type\":\"box\",\"box\":{\"top\":0.1,\"bottom\":0.36,\"left\":0.61,\"right\":0.87},\"confidence\":0.89},\"has_triangle\":{\"type\":\"noul\",\"noul\":0.02},\"has_square\":{\"type\":\"noul\",\"noul\":0.99},\"colour\":{\"type\":\"choice\",\"choice\":\"Blue\",\"confidence\":1.0,\"probabilities\":{\"Red\":0.0,\"Green\":0.0,\"Blue\":1.0}}},\"usage\":{\"input_tokens\":827,\"output_tokens\":104}}")

expect live_boxes.map_ok(|r| r.box("square")) == Ok(Ok({ top: 0.48, bottom: 0.74, left: 0.25, right: 0.52, confidence: Ok(0.68) }))
expect live_boxes.map_ok(|r| r.box("circle").map_ok(|b| b.confidence)) == Ok(Ok(Ok(0.89)))
expect live_boxes.map_ok(|r| r.noul("has_triangle")) == Ok(Ok({ value: False, probability: 0.02 }))

# The schema allows a null confidence on a box answer.
expect Response.parse("{\"model\":\"m\",\"answers\":{\"mug\":{\"type\":\"box\",\"box\":{\"top\":0.2,\"bottom\":0.66,\"left\":0.19,\"right\":0.68},\"confidence\":null}}}").map_ok(|r| r.box("mug").map_ok(|b| b.confidence)) == Ok(Ok(Err(NotReported)))
expect Response.parse("{\"model\":\"m\",\"answers\":{\"mug\":{\"type\":\"box\"}}}").map_ok(|r| r.box("mug")) == Ok(Err(IncompleteAnswer("mug")))

# An answer type this version does not know is kept out of the way, not an error.
expect Response.parse("{\"model\":\"m\",\"answers\":{\"later\":{\"type\":\"rank\",\"order\":[1,2]}}}").map_ok(|r| r.names()) == Ok(["later"])

# Fixture: a response from the live API (jev-latest, 2026-12-15) to a request
# built by this package, with tag labels, a label containing a space, a score
# and two nouls.
live : Try(Response, [MalformedJson(Str)])
live = Response.parse("{\"model\":\"jev-1.14.0\",\"answers\":{\"kind\":{\"type\":\"choice\",\"choice\":\"Billing\",\"confidence\":1.0,\"probabilities\":{\"Billing\":1.0,\"Bug\":0.0,\"Feature\":0.0,\"Other\":0.0}},\"plain\":{\"type\":\"choice\",\"choice\":\"Billing\",\"confidence\":1.0,\"probabilities\":{\"Billing\":1.0,\"Bug\":0.0,\"Feature\":0.0}},\"tone\":{\"type\":\"choice\",\"choice\":\"calm\",\"confidence\":0.46,\"probabilities\":{\"angry\":0.36,\"calm\":0.64,\"very excited\":0.0}},\"urgency\":{\"type\":\"score\",\"score\":1.82,\"confidence\":0.74,\"legend\":{\"0\":\"Can wait\",\"1\":\"This week\",\"2\":\"Today\"},\"probabilities\":{\"0\":0.0,\"1\":0.17,\"2\":0.83}},\"abusive\":{\"type\":\"noul\",\"noul\":0.02},\"spam\":{\"type\":\"noul\",\"noul\":0.11}},\"usage\":{\"input_tokens\":551,\"output_tokens\":167}}")

live_kind : Response -> Try([Billing, Bug, Feature, Other], _)
live_kind = |response| {
	answer = response.choice("kind")?
	Ok(answer.value)
}

expect live.map_ok(|r| r.model()) == Ok("jev-1.14.0")
expect live.map_ok(live_kind) == Ok(Ok(Billing))
expect live.map_ok(|r| r.choice_label("tone").map_ok(|a| (a.value, a.confidence, a.probabilities.get("very excited")))) == Ok(Ok(("calm", 0.46, Ok(0.0))))
expect live.map_ok(|r| r.score("urgency")) == Ok(Ok({ value: 1.82, confidence: 0.74, probabilities: [0.0, 0.17, 0.83] }))
expect live.map_ok(|r| r.noul("abusive")) == Ok(Ok({ value: False, probability: 0.02 }))
expect live.map_ok(|r| r.usage().is_ok()) == Ok(True)

# HTTP-level errors. The 422 body is the schema's `HTTPValidationError` example.
api_error : U16, Str -> Try((U16, Str), _)
api_error = |status, body|
	match Response.from_http(status, body) {
		Err(ApiError(problem)) => Ok((problem.status, problem.message))
		Err(MalformedJson(_)) => Err(WasMalformedJson)
		Ok(_) => Err(WasOk)
	}

expect api_error(422, "{\"detail\":[{\"loc\":[\"body\",\"state\"],\"msg\":\"Field required\",\"type\":\"missing\"}]}") == Ok((422, "Field required"))
# Fixture: the live API's body for an unknown model, captured 2026-12-15.
expect api_error(400, "{\"detail\":{\"error_type\":\"api_usage_error\",\"message\":\"Unknown model: jev-nope\"}}") == Ok((400, "Unknown model: jev-nope"))

# Fixture: a live 422 whose `loc` mixes strings and numbers, captured 2026-12-15.
expect api_error(422, "{\"detail\":[{\"type\":\"json_invalid\",\"loc\":[\"body\",0],\"msg\":\"JSON decode error\",\"input\":\"{}\",\"ctx\":{\"error\":\"Expecting value\"}}]}") == Ok((422, "JSON decode error"))

# Fixture: the live API's body for an image request sent without the images
# header, captured 2026-12-15.
expect api_error(400, "{\"detail\":{\"error_type\":\"api_usage_error\",\"message\":\"Images are experimental. Send the header TypeSafe-Danger-Zone-Images: true to use them.\"}}") == Ok((400, "Images are experimental. Send the header TypeSafe-Danger-Zone-Images: true to use them."))

expect api_error(401, "{\"error\":{\"message\":\"bad key\"}}") == Ok((401, "bad key"))
expect api_error(429, "{\"error\":\"slow down\"}") == Ok((429, "slow down"))
expect api_error(500, "{\"message\":\"boom\"}") == Ok((500, "boom"))
expect api_error(403, "{\"detail\":\"no access\"}") == Ok((403, "no access"))
expect api_error(503, "upstream down") == Ok((503, "upstream down"))
expect Response.from_http(200, sample).map_ok(|r| r.model()) == Ok("jev-1.13.0")

reason_of : U16 -> Try(Str, _)
reason_of = |status|
	match Response.from_http(status, "") {
		Err(ApiError(problem)) => Ok(Str.inspect(problem.reason))
		_ => Err(NotAnApiError)
	}

expect [400, 401, 403, 404, 422, 429, 500, 302].map(reason_of) == [Ok("BadRequest"), Ok("Unauthorized"), Ok("Forbidden"), Ok("NotFound"), Ok("InvalidRequest"), Ok("RateLimited"), Ok("ServerError"), Ok("UnexpectedStatus")]
