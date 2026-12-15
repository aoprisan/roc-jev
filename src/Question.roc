import Internal/JsonText as JsonText
import Internal/Label as Label

## One question put to Jev about the request's state.
##
## Wire shapes follow the `NoulQuestion`, `ChoiceQuestion` and `ScoreQuestion`
## schemas in typesafe-ai/typesafe-sdk-python @ 023fdc9,
## `src/typesafe_sdk/_schemas/models.py` (generated from
## https://api.typesafe.ai/openapi.json).
Question :: {
	instructions : Str,
	kind : [
		Noul({ yes : Str, no : Str }),
		Choice(List({ label : Str, description : Str })),
		Score(List(Str)),
		Box,
	],
}.{

	## A yes/no question. Jev answers with the probability of "yes".
	##
	## ```roc
	## Question.noul("Is this message about billing?")
	## ```
	noul : Str -> Question
	noul = |instructions| { instructions: instructions, kind: Noul({ yes: "", no: "" }) }

	## A yes/no question that also describes what counts as yes and as no.
	noul_described : Str, { yes : Str, no : Str } -> Question
	noul_described = |instructions, outcomes| { instructions: instructions, kind: Noul(outcomes) }

	## A question whose answer is one tag of your own union. The tag names are
	## the labels sent to Jev, so nothing is written twice.
	##
	## ```roc
	## Question.choice("What is this ticket about?", [Billing, Bug, Feature])
	## ```
	choice : Str, List(a) -> Question where [a.Json.Encodable([])]
	choice = |instructions, tags| {
		options = tags.map(|tag| { label: Label.from_tag(tag), description: "" })
		{ instructions: instructions, kind: Choice(options) }
	}

	## Like [Question.choice], with a description of each tag to guide Jev.
	choice_described : Str, List((a, Str)) -> Question where [a.Json.Encodable([])]
	choice_described = |instructions, described| {
		options = described.map(|pair| { label: Label.from_tag(pair.0), description: pair.1 })
		{ instructions: instructions, kind: Choice(options) }
	}

	## A choice between arbitrary label strings, each with a description
	## (`""` for none). Use it when labels cannot be tag names; read the answer
	## with `Response.choice_label`.
	choice_labels : Str, List((Str, Str)) -> Question
	choice_labels = |instructions, labelled| {
		options = labelled.map(|pair| { label: pair.0, description: pair.1 })
		{ instructions: instructions, kind: Choice(options) }
	}

	## A rating against ordered levels. The first description is score 0, the
	## next is 1, and so on. Jev answers with a number that can fall between
	## levels.
	##
	## ```roc
	## Question.score("How urgent is this?", ["Can wait", "This week", "Today"])
	## ```
	score : Str, List(Str) -> Question
	score = |instructions, levels| { instructions: instructions, kind: Score(levels) }

	## A question that locates something in an image. The instructions name
	## the target and the image: "the coffee mug in `photo`". Jev answers
	## with a bounding box, read with `Response.box`.
	##
	## Box questions are experimental in the API and need an image in the
	## request (`Request.with_image`). There is no "not found" answer: ask a
	## [Question.noul] alongside to learn whether the target is there at all.
	##
	## ```roc
	## Question.box("the coffee mug in `photo`")
	## ```
	box : Str -> Question
	box = |instructions| { instructions: instructions, kind: Box }

	## What kind of question this is: for a choice its labels in order, for a
	## score its number of levels.
	shape : Question -> [Noul, Choice(List(Str)), Score(U64), Box]
	shape = |question|
		match question.kind {
			Noul(_) => Noul
			Choice(options) => Choice(options.map(|option| option.label))
			Score(levels) => Score(levels.len())
			Box => Box
		}

	## The question as a JSON object, as it appears under its name in the
	## request's `questions` map.
	to_json : Question -> Str
	to_json = |question| {
		instructions =
			if question.instructions.is_empty() {
				[]
			} else {
				[("instructions", JsonText.str(question.instructions))]
			}

		typed = match question.kind {
			Noul(outcomes) => {
				yes = if (outcomes.yes.is_empty()) [] else [("true", JsonText.str(outcomes.yes))]
				no = if (outcomes.no.is_empty()) [] else [("false", JsonText.str(outcomes.no))]
				described = yes.concat(no)
				criteria = if (described.is_empty()) [] else [("criteria", JsonText.object(described))]
				[("type", JsonText.str("noul"))].concat(criteria)
			}

			Choice(options) => {
				members = options.map(
					|option| (
						option.label,
						if (option.description.is_empty()) "null" else JsonText.str(option.description),
					),
				)
				[("type", JsonText.str("choice")), ("criteria", JsonText.object(members))]
			}

			Score(levels) => [("type", JsonText.str("score")), ("criteria", JsonText.array(levels.map(JsonText.str)))]

			Box => [("type", JsonText.str("box"))]
		}

		JsonText.object(typed.concat(instructions))
	}
}

# Fixture: the schema's `questions` example, models.py @ 023fdc9:
# {"billing": {"instructions": "Is this message about billing?", "type": "noul"}}
expect Question.noul("Is this message about billing?").to_json() == "{\"type\":\"noul\",\"instructions\":\"Is this message about billing?\"}"

# Fixture: the schema's noul criteria example,
# {"false": "A legitimate conversation", "true": "Unsolicited advertising"}
expect Question.noul_described("", { yes: "Unsolicited advertising", no: "A legitimate conversation" }).to_json() == "{\"type\":\"noul\",\"criteria\":{\"true\":\"Unsolicited advertising\",\"false\":\"A legitimate conversation\"}}"

expect Question.choice("What is this ticket about?", [Billing, Bug, Feature]).to_json() == "{\"type\":\"choice\",\"criteria\":{\"Billing\":null,\"Bug\":null,\"Feature\":null},\"instructions\":\"What is this ticket about?\"}"

expect Question.choice_described("", [(Angry, "An upset or hostile message"), (Calm, "A neutral or polite message")]).to_json() == "{\"type\":\"choice\",\"criteria\":{\"Angry\":\"An upset or hostile message\",\"Calm\":\"A neutral or polite message\"}}"

# Fixture: the schema's choice criteria example (lowercase labels).
expect Question.choice_labels("What is the tone of this message?", [("angry", "An upset or hostile message"), ("calm", "")]).to_json() == "{\"type\":\"choice\",\"criteria\":{\"angry\":\"An upset or hostile message\",\"calm\":null},\"instructions\":\"What is the tone of this message?\"}"

# Fixture: the schema's score criteria example.
expect Question.score("How urgent is this message?", ["Can wait", "Needs attention this week", "Needs attention today"]).to_json() == "{\"type\":\"score\",\"criteria\":[\"Can wait\",\"Needs attention this week\",\"Needs attention today\"],\"instructions\":\"How urgent is this message?\"}"

# Fixture: the Box request example at https://docs.typesafe.ai/primitives/box.md,
# {"type": "box", "instructions": "the coffee mug in `photo`"}
expect Question.box("the coffee mug in `photo`").to_json() == "{\"type\":\"box\",\"instructions\":\"the coffee mug in `photo`\"}"
expect Question.box("x").shape() == Box

expect Question.noul("x").shape() == Noul
expect Question.choice("x", [A, B]).shape() == Choice(["A", "B"])
expect Question.score("x", ["low", "high"]).shape() == Score(2)
