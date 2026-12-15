# Choice labels as tag names. A payload-free tag encodes to its name as a JSON
# string and parses back, so a tag union is both the label list and the decoder.
Label :: [].{
	# The label for a payload-free tag: `Billing` gives "Billing".
	from_tag : a -> Str where [a.Json.Encodable([])]
	from_tag = |tag| Json.to_str(tag).drop_prefix("\"").drop_suffix("\"")

	# The tag named by a label, in whichever union the caller expects.
	to_tag : Str -> Try(a, [UnknownLabel(Str)]) where [a.Json.Parseable([InvalidJson(Str)])]
	to_tag = |label| {
		parsed : Try(a, [InvalidJson(Str)])
		parsed = Json.parse(Json.to_str(label))
		parsed.map_err(|_| UnknownLabel(label))
	}
}

expect Label.from_tag(Billing) == "Billing"

known : Try([Billing, Bug], _)
known = Label.to_tag("Bug")
expect known == Ok(Bug)

unknown : Try([Billing, Bug], _)
unknown = Label.to_tag("Spam")
expect unknown == Err(UnknownLabel("Spam"))
