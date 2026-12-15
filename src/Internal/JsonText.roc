# Hand-assembled JSON text. System One request bodies have objects with dynamic
# keys and per-question shapes, which the derived encoders cannot express, so
# the package joins already-encoded fragments instead.
JsonText :: [].{
	# A JSON string literal, escaped by the builtin encoder.
	str : Str -> Str
	str = |text| Json.to_str(text)

	# A JSON object from (key, already-encoded value) pairs, in the given order.
	object : List((Str, Str)) -> Str
	object = |fields| {
		members = fields.map(|field| "${Json.to_str(field.0)}:${field.1}")
		"{${Str.join_with(members, ",")}}"
	}

	# A JSON array from already-encoded values.
	array : List(Str) -> Str
	array = |items| "[${Str.join_with(items, ",")}]"
}

expect JsonText.str("a\"b") == "\"a\\\"b\""
expect JsonText.object([]) == "{}"
expect JsonText.object([("a", "1"), ("b", JsonText.str("x"))]) == "{\"a\":1,\"b\":\"x\"}"
expect JsonText.array([JsonText.str("x"), "2"]) == "[\"x\",2]"
