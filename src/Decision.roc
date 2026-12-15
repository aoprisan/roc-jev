## Turn Jev's probabilities into decisions your code can branch on. Each helper
## takes the confidence you require and answers `Unsure` rather than guessing.
Decision :: [].{

	## Gate on a noul answer. `Pass` when the probability of "yes" is at least
	## `min_confidence`, `Fail` when the probability of "no" is, else `Unsure`.
	##
	## ```roc
	## match Decision.gate(response.noul("safe_to_dispatch")?, 0.95) {
	##     Pass => dispatch!()
	##     Fail => hold!()
	##     Unsure => ask_operator!()
	## }
	## ```
	gate : { value : Bool, probability : F64 }, F64 -> [Pass, Fail, Unsure]
	gate = |answer, min_confidence|
		if answer.probability >= min_confidence {
			Pass
		} else if 1.0 - answer.probability >= min_confidence {
			Fail
		} else {
			Unsure
		}

	## Accept a choice only when Jev's confidence in it is at least
	## `min_confidence`. `Unsure` still carries the best guess.
	classify : { value : a, confidence : F64, probabilities : Dict(Str, F64) }, F64 -> [Confident(a), Unsure(a)]
	classify = |answer, min_confidence|
		if answer.confidence >= min_confidence {
			Confident(answer.value)
		} else {
			Unsure(answer.value)
		}

	## Gate on a score answer. `Pass` when the score is at least `threshold`,
	## `Fail` when it is below, and `Unsure` when Jev's confidence is under
	## `min_confidence` either way.
	score : { value : F64, confidence : F64, probabilities : List(F64) }, { threshold : F64, min_confidence : F64 } -> [Pass, Fail, Unsure]
	score = |answer, limits|
		if answer.confidence < limits.min_confidence {
			Unsure
		} else if answer.value >= limits.threshold {
			Pass
		} else {
			Fail
		}
}

expect Decision.gate({ value: True, probability: 0.98 }, 0.95) == Pass
expect Decision.gate({ value: False, probability: 0.02 }, 0.95) == Fail
expect Decision.gate({ value: True, probability: 0.7 }, 0.95) == Unsure
expect Decision.gate({ value: True, probability: 0.5 }, 0.5) == Pass

expect Decision.classify({ value: Bug, confidence: 0.9, probabilities: Dict.empty() }, 0.8) == Confident(Bug)
expect Decision.classify({ value: Bug, confidence: 0.6, probabilities: Dict.empty() }, 0.8) == Unsure(Bug)

expect Decision.score({ value: 1.7, confidence: 0.9, probabilities: [] }, { threshold: 1.5, min_confidence: 0.8 }) == Pass
expect Decision.score({ value: 0.4, confidence: 0.9, probabilities: [] }, { threshold: 1.5, min_confidence: 0.8 }) == Fail
expect Decision.score({ value: 1.7, confidence: 0.5, probabilities: [] }, { threshold: 1.5, min_confidence: 0.8 }) == Unsure
