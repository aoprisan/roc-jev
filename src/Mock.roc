import Internal/JsonText as JsonText
import Question
import Response

## Canned responses, so apps and tests run with no network and no key.
Mock :: [].{

	## A response body answering every question the same way each time: a
	## noul is a confident yes, a choice is its first label, and a score is
	## its top level.
	body : List((Str, Question)) -> Str
	body = |questions| Mock.body_with(questions, [])

	## Like [Mock.body], with chosen answers for some questions by name:
	## `Noul(probability)`, `Choice(label)` or `Score(value)`. An override whose
	## kind does not match its question is ignored.
	##
	## ```roc
	## Mock.body_with(questions, [("kind", Choice("Bug")), ("spam", Noul(0.1))])
	## ```
	body_with : List((Str, Question)), List((Str, [Noul(F64), Choice(Str), Score(F64)])) -> Str
	body_with = |questions, overrides| {
		answers = questions.map(
			|entry| {
				override = overrides.find_first(|candidate| candidate.0 == entry.0).map_ok(|found| found.1)
				(entry.0, answer_json(entry.1, override))
			},
		)
		JsonText.object([
			("model", JsonText.str("jev-mock")),
			("answers", JsonText.object(answers)),
			("usage", JsonText.object([("input_tokens", "0"), ("output_tokens", "0")])),
		])
	}

	## The parsed form of [Mock.body].
	answer : List((Str, Question)) -> Try(Response, [MalformedJson(Str)])
	answer = |questions| Response.parse(Mock.body(questions))

	## The parsed form of [Mock.body_with].
	answer_with : List((Str, Question)), List((Str, [Noul(F64), Choice(Str), Score(F64)])) -> Try(Response, [MalformedJson(Str)])
	answer_with = |questions, overrides| Response.parse(Mock.body_with(questions, overrides))
}

answer_json : Question, Try([Noul(F64), Choice(Str), Score(F64)], [NotFound]) -> Str
answer_json = |question, override|
	match question.shape() {
		Noul => {
			probability = match override {
				Ok(Noul(chosen)) => chosen
				_ => 1.0
			}
			JsonText.object([("type", JsonText.str("noul")), ("noul", probability.to_str())])
		}

		Choice(labels) => {
			picked = match override {
				Ok(Choice(chosen)) => chosen
				_ => labels.first() ?? ""
			}
			probabilities = labels.map(|label| (label, if (label == picked) "1" else "0"))
			JsonText.object([
				("type", JsonText.str("choice")),
				("choice", JsonText.str(picked)),
				("confidence", "1"),
				("probabilities", JsonText.object(probabilities)),
			])
		}

		Score(levels) => {
			top = if (levels == 0) 0 else levels - 1
			value = match override {
				Ok(Score(chosen)) => chosen.to_str()
				_ => top.to_str()
			}
			var $probabilities = []
			for level in 0..<levels {
				$probabilities = $probabilities.append((level.to_str(), if (level == top) "1" else "0"))
			}
			JsonText.object([
				("type", JsonText.str("score")),
				("score", value),
				("confidence", "1"),
				("probabilities", JsonText.object($probabilities)),
			])
		}
	}

sample_questions : List((Str, Question))
sample_questions = [
	("spam", Question.noul("Is this spam?")),
	("kind", Question.choice("What is this ticket about?", [Billing, Bug, Feature])),
	("urgency", Question.score("How urgent?", ["Can wait", "This week", "Today"])),
]

kind_in : Try(Response, [MalformedJson(Str)]) -> Try([Billing, Bug, Feature], _)
kind_in = |parsed| {
	response = parsed?
	answer = response.choice("kind")?
	Ok(answer.value)
}

expect Mock.body([("spam", Question.noul("Is this spam?"))]) == "{\"model\":\"jev-mock\",\"answers\":{\"spam\":{\"type\":\"noul\",\"noul\":1}},\"usage\":{\"input_tokens\":0,\"output_tokens\":0}}"
expect Mock.answer(sample_questions).map_ok(|r| r.model()) == Ok("jev-mock")
expect Mock.answer(sample_questions).map_ok(|r| r.noul("spam")) == Ok(Ok({ value: True, probability: 1.0 }))
expect kind_in(Mock.answer(sample_questions)) == Ok(Billing)
expect Mock.answer(sample_questions).map_ok(|r| r.score("urgency")) == Ok(Ok({ value: 2.0, confidence: 1.0, probabilities: [0.0, 0.0, 1.0] }))

overridden : Try(Response, [MalformedJson(Str)])
overridden = Mock.answer_with(sample_questions, [("kind", Choice("Bug")), ("spam", Noul(0.1)), ("urgency", Score(0.5))])

expect kind_in(overridden) == Ok(Bug)
expect overridden.map_ok(|r| r.noul("spam")) == Ok(Ok({ value: False, probability: 0.1 }))
expect overridden.map_ok(|r| r.score("urgency").map_ok(|a| a.value)) == Ok(Ok(0.5))
expect overridden.map_ok(|r| r.choice_label("kind").map_ok(|a| a.probabilities.get("Bug"))) == Ok(Ok(Ok(1.0)))

# A mismatched override is ignored, and a label outside the union is an error.
expect kind_in(Mock.answer_with(sample_questions, [("kind", Noul(0.3))])) == Ok(Billing)
expect kind_in(Mock.answer_with(sample_questions, [("kind", Choice("Spam"))])) == Err(UnknownLabel("Spam"))
