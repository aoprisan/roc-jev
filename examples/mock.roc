## Typed decisions with no network: the smallest complete use of the package.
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
