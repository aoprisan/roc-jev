import Internal/JsonText as JsonText
import Model
import Question

## A System One request: a model, the state the questions are about, and the
## named questions. The package only builds the body; your app sends it with
## `POST` to `Api.system_one_url`.
##
## Wire shape follows `SystemOneRequest` in typesafe-ai/typesafe-sdk-python
## @ 023fdc9, `src/typesafe_sdk/_schemas/models.py`.
Request :: {
	model : Model,
	state_json : Str,
	questions : List((Str, Question)),
}.{

	## A request whose state is plain text. Each question has a name of your
	## choosing; the answer comes back under the same name.
	##
	## ```roc
	## Request.new(Model.latest, "I was charged twice.", [("billing", Question.noul("Is this about billing?"))])
	## ```
	new : Model, Str, List((Str, Question)) -> Request
	new = |which_model, state, named_questions| { model: which_model, state_json: JsonText.str(state), questions: named_questions }

	## Replace the state with structured data: any record, list or other value
	## the builtin JSON encoder accepts.
	##
	## ```roc
	## request.with_state({ subject: "Duplicate charge", message: "Please help." })
	## ```
	with_state : Request, a -> Request where [a.Json.Encodable([])]
	with_state = |request, state| { ..request, state_json: Json.to_str(state) }

	## The model this request names.
	model : Request -> Model
	model = |request| request.model

	## The named questions, in the order given.
	questions : Request -> List((Str, Question))
	questions = |request| request.questions

	## The JSON body to send. Fails on a request the API would reject: no
	## questions, an unnamed or repeated question, a choice with no labels or
	## a repeated label, or a score with no levels.
	to_json : Request -> Try(
		Str,
		[
			NoQuestions,
			EmptyQuestionName,
			DuplicateQuestion(Str),
			NoChoices(Str),
			DuplicateLabel({ question : Str, label : Str }),
			NoLevels(Str),
		],
	)
	to_json = |request| {
		if request.questions.is_empty() {
			return Err(NoQuestions)
		}

		var $seen = []
		for entry in request.questions {
			name = entry.0
			if name.is_empty() {
				return Err(EmptyQuestionName)
			}
			if $seen.contains(name) {
				return Err(DuplicateQuestion(name))
			}
			$seen = $seen.append(name)

			match entry.1.shape() {
				Noul => {}
				Choice(labels) => {
					if labels.is_empty() {
						return Err(NoChoices(name))
					}
					var $labels = []
					for label in labels {
						if $labels.contains(label) {
							return Err(DuplicateLabel({ question: name, label: label }))
						}
						$labels = $labels.append(label)
					}
				}

				Score(levels) =>
					if levels == 0 {
						return Err(NoLevels(name))
					}
			}
		}

		Ok(
			JsonText.object(
				[
					("model", JsonText.str(request.model.to_str())),
					("state", request.state_json),
					("questions", JsonText.object(request.questions.map(|entry| (entry.0, entry.1.to_json())))),
				],
			),
		)
	}
}

billing : Question
billing = Question.noul("Is this message about billing?")

# Fixture: model, state and questions examples from `SystemOneRequest`,
# models.py @ 023fdc9.
expect Request.new(Model.latest, "I was charged twice. Please help.", [("billing", billing)]).to_json() == Ok("{\"model\":\"jev-latest\",\"state\":\"I was charged twice. Please help.\",\"questions\":{\"billing\":{\"type\":\"noul\",\"instructions\":\"Is this message about billing?\"}}}")

# Fixture: the schema's structured state example.
expect Request.new(Model.latest, "", [("billing", billing)]).with_state({ message: "Please help.", subject: "Duplicate charge" }).to_json() == Ok("{\"model\":\"jev-latest\",\"state\":{\"message\":\"Please help.\",\"subject\":\"Duplicate charge\"},\"questions\":{\"billing\":{\"type\":\"noul\",\"instructions\":\"Is this message about billing?\"}}}")

expect Request.new(Model.latest, "x", []).to_json() == Err(NoQuestions)
expect Request.new(Model.latest, "x", [("", billing)]).to_json() == Err(EmptyQuestionName)
expect Request.new(Model.latest, "x", [("a", billing), ("a", billing)]).to_json() == Err(DuplicateQuestion("a"))
expect Request.new(Model.latest, "x", [("kind", Question.choice_labels("?", []))]).to_json() == Err(NoChoices("kind"))
expect Request.new(Model.latest, "x", [("kind", Question.choice("?", [Bug, Bug]))]).to_json() == Err(DuplicateLabel({ question: "kind", label: "Bug" }))
expect Request.new(Model.latest, "x", [("urgency", Question.score("?", []))]).to_json() == Err(NoLevels("urgency"))
expect Request.new(Model.preview, "x", [("a", billing)]).model().to_str() == "jev-preview"
expect Request.new(Model.latest, "x", [("a", billing)]).questions().len() == 1
