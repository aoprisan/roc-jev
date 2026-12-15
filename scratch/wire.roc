# Recon section 5: does the real System One wire format fit the derived JSON codecs?
# Shapes from typesafe-ai/typesafe-sdk-python @ 023fdc9, src/typesafe_sdk/_schemas/models.py
# (generated from https://api.typesafe.ai/openapi.json).

Ticket : [Billing, Bug, Feature]

# One record covers every answer type: fields an answer lacks are optional,
# and the `type` discriminator and unknown fields are ignored.
RawAnswer(label) : {
	noul ?: F64,
	choice ?: label,
	score ?: F64,
	confidence ?: F64,
	probabilities ?: Dict(Str, F64),
}

Response(label) : {
	model : Str,
	answers : Dict(Str, RawAnswer(label)),
	usage : { input_tokens : U64, output_tokens : U64 },
}

parse_response : Str -> Try(Response(Ticket), _)
parse_response = |body| Json.parse(body)

body =
	"{\"model\":\"jev-1.13.0\",\"answers\":{\"kind\":{\"type\":\"choice\",\"choice\":\"Bug\",\"confidence\":0.9,\"probabilities\":{\"Billing\":0.1,\"Bug\":0.8,\"Feature\":0.1}},\"spam\":{\"type\":\"noul\",\"noul\":0.98}},\"usage\":{\"input_tokens\":120,\"output_tokens\":12},\"extra\":1}"

kind_of : Str -> Try(Ticket, _)
kind_of = |text| {
	response = parse_response(text)?
	answer = response.answers.get("kind")?
	answer.?choice
}

expect kind_of(body) == Ok(Bug)
expect parse_response(body).map_ok(|r| r.answers.get("spam").map_ok(|a| a.?noul)) == Ok(Ok(Ok(0.98)))

# Request side: the question map and choice criteria are objects with dynamic keys.
Question : { type : Str, instructions ?: Str, criteria ?: Dict(Str, Str) }

request_json : Str
request_json = Json.to_str({
	model: "jev-latest",
	state: "I was charged twice. Please help.",
	questions: Dict.from_list([
		("kind", { type: "choice", instructions: "What is this ticket about?", criteria: Dict.from_list([("Billing", "Money"), ("Bug", "Broken")]) }),
	]),
})

main! = |_args| {
	echo!("${request_json}\n")
	Ok({})
}
