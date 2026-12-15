# A confidence value that the API may send as a number or as `null`. The
# derived decoders reject `null` for a number, so this type reads both.
# The schema allows `null` for box answers (`BoxAnswer.confidence` in
# typesafe-ai/typesafe-sdk-python @ 023fdc9).
Confidence := [Known(F64), Unknown].{
	parser_for : encoding -> (state -> Try({ value : Confidence, rest : state }, err))
		where [
			encoding.parse_f64 : encoding, state -> Try({ value : F64, rest : state }, err),
			encoding.parse_null : encoding, state -> Try(state, err),
		]
	parser_for = |encoding| {
		Encoding : encoding

		|state|
			match Encoding.parse_null(encoding, state) {
				Ok(rest) => Ok({ value: Confidence.Unknown, rest: rest })
				Err(_) => {
					parsed = Encoding.parse_f64(encoding, state)?
					Ok({ value: Confidence.Known(parsed.value), rest: parsed.rest })
				}
			}
	}

	to_try : Confidence -> Try(F64, [NotReported])
	to_try = |confidence|
		match confidence {
			Known(value) => Ok(value)
			Unknown => Err(NotReported)
		}
}

read : Str -> Try(Try(F64, [NotReported]), [InvalidJson(Str)])
read = |text| {
	parsed : Try({ confidence : Confidence }, [InvalidJson(Str)])
	parsed = Json.parse(text)
	parsed.map_ok(|record| record.confidence.to_try())
}

expect read("{\"confidence\":0.9}") == Ok(Ok(0.9))
expect read("{\"confidence\":1}") == Ok(Ok(1.0))
expect read("{\"confidence\":null}") == Ok(Err(NotReported))
expect read("{\"confidence\":\"high\"}").is_err()
