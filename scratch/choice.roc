# Recon section 3: how far can a Jev Choice answer be typed as a tag union?

Ticket : [Billing, Bug, Feature]

# ---- Level a: hand-written decoder per question (baseline) ----
ticket_from_label : Str -> Try(Ticket, [UnknownLabel(Str)])
ticket_from_label = |label|
	match label {
		"Billing" => Ok(Billing)
		"Bug" => Ok(Bug)
		"Feature" => Ok(Feature)
		other => Err(UnknownLabel(other))
	}

expect ticket_from_label("Bug") == Ok(Bug)
expect ticket_from_label("Spam") == Err(UnknownLabel("Spam"))

# ---- Level b: one declaration gives both the label list and the decoder ----
ticket_choices : List((Str, Ticket))
ticket_choices = [("billing", Billing), ("bug", Bug), ("feature", Feature)]

labels_of : List((Str, a)) -> List(Str)
labels_of = |pairs| pairs.map(|pair| pair.0)

decode_with : List((Str, a)), Str -> Try(a, [UnknownLabel(Str)])
decode_with = |pairs, label|
	match pairs.find_first(|pair| pair.0 == label) {
		Ok(pair) => Ok(pair.1)
		Err(_) => Err(UnknownLabel(label))
	}

expect labels_of(ticket_choices) == ["billing", "bug", "feature"]
expect decode_with(ticket_choices, "feature") == Ok(Feature)
expect decode_with(ticket_choices, "spam") == Err(UnknownLabel("spam"))

# ---- Level c: derived codecs, no label strings written at all ----
# A payload-free tag encodes to its name as a JSON string, and parses back.
label_of : a -> Str where [a.Json.Encodable([])]
label_of = |tag| Json.to_str(tag).drop_prefix("\"").drop_suffix("\"")

labels : List(a) -> List(Str) where [a.Json.Encodable([])]
labels = |tags| tags.map(label_of)

decode_label : Str -> Try(a, [UnknownLabel(Str)])
	where [a.Json.Parseable([InvalidJson(Str)])]
decode_label = |label| {
	parsed : Try(a, [InvalidJson(Str)])
	parsed = Json.parse(Json.to_str(label))
	parsed.map_err(|_| UnknownLabel(label))
}

all_tickets : List(Ticket)
all_tickets = [Billing, Bug, Feature]

expect labels(all_tickets) == ["Billing", "Bug", "Feature"]

decoded_ticket : Try(Ticket, _)
decoded_ticket = decode_label("Bug")
expect decoded_ticket == Ok(Bug)

unknown_ticket : Try(Ticket, _)
unknown_ticket = decode_label("Spam")
expect unknown_ticket == Err(UnknownLabel("Spam"))

# The whole response body decodes straight into a record whose field is the union.
Answer : { answer : Ticket, probabilities : Dict(Str, F64) }

parse_answer : Str -> Try(Answer, _)
parse_answer = |body| Json.parse(body)

expect parse_answer("{\"answer\":\"Bug\",\"probabilities\":{\"Billing\":0.1,\"Bug\":0.8,\"Feature\":0.1}}").map_ok(|a| a.answer) == Ok(Bug)
expect parse_answer("{\"answer\":\"Spam\",\"probabilities\":{}}").is_err()

# The compiler rejects a match that forgets a case (see choice_missing_case.roc).
route : Ticket -> Str
route = |ticket|
	match ticket {
		Billing => "finance"
		Bug => "engineering"
		Feature => "product"
	}

expect route(Bug) == "engineering"

main! = |_args| {
	echo!("labels: ${Str.inspect(labels(all_tickets))}\n")
	Ok({})
}
