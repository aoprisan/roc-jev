import Image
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
	images : List((Str, Image)),
}.{

	## A request whose state is plain text. Each question has a name of your
	## choosing; the answer comes back under the same name.
	##
	## ```roc
	## Request.new(Model.latest, "I was charged twice.", [("billing", Question.noul("Is this about billing?"))])
	## ```
	new : Model, Str, List((Str, Question)) -> Request
	new = |which_model, state, named_questions| { model: which_model, state_json: JsonText.str(state), questions: named_questions, images: [] }

	## Replace the state with structured data: any record, list or other value
	## the builtin JSON encoder accepts.
	##
	## ```roc
	## request.with_state({ subject: "Duplicate charge", message: "Please help." })
	## ```
	with_state : Request, a -> Request where [a.Json.Encodable([])]
	with_state = |request, state| { ..request, state_json: Json.to_str(state) }

	## Attach an image under a reference string of your choosing. Write that
	## reference wherever the image belongs: as the state, as a field of a
	## structured state, or inside a question's instructions or a choice
	## description. Jev receives the image in its place.
	##
	## References are matched as plain text, so pick one that cannot occur in
	## your text by accident, such as a fresh UUID per image. Send the request
	## with `Api.headers_with_images`.
	##
	## ```roc
	## Request.new(Model.latest, "", [("mug", Question.box("the coffee mug in `photo`"))])
	##     .with_state({ photo: "6e1d0b7c-kitchen" })
	##     .with_image("6e1d0b7c-kitchen", Image.jpg(bytes))
	## ```
	with_image : Request, Str, Image -> Request
	with_image = |request, reference, image| { ..request, images: request.images.append((reference, image)) }

	## Whether the request carries an image or a box question. Such requests
	## must be sent with `Api.headers_with_images`.
	uses_images : Request -> Bool
	uses_images = |request|
		!request.images.is_empty() or request.questions.any(|entry| entry.1.shape() == Box)

	## The model this request names.
	model : Request -> Model
	model = |request| request.model

	## The named questions, in the order given.
	questions : Request -> List((Str, Question))
	questions = |request| request.questions

	## The JSON body to send. Fails on a request the API would reject: no
	## questions, an unnamed or repeated question, a choice with no labels or
	## a repeated label, a score with no levels, an image whose reference is
	## blank, repeated or written nowhere in the state or questions, or a box
	## question with no image to look at.
	to_json : Request -> Try(
		Str,
		[
			NoQuestions,
			EmptyQuestionName,
			DuplicateQuestion(Str),
			NoChoices(Str),
			DuplicateLabel({ question : Str, label : Str }),
			NoLevels(Str),
			BlankImageReference,
			DuplicateImage(Str),
			UnusedImage(Str),
			BoxWithoutImage(Str),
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

				Box =>
					if request.images.is_empty() {
						return Err(BoxWithoutImage(name))
					}
			}
		}

		questions_json = JsonText.object(request.questions.map(|entry| (entry.0, entry.1.to_json())))

		var $references = []
		for attached in request.images {
			reference = attached.0
			if reference.trim().is_empty() {
				return Err(BlankImageReference)
			}
			if $references.contains(reference) {
				return Err(DuplicateImage(reference))
			}
			$references = $references.append(reference)

			# The API matches references as plain text inside strings. Compare the
			# JSON-escaped reference against the encoded state and questions.
			escaped = JsonText.str(reference).drop_prefix("\"").drop_suffix("\"")
			if !(request.state_json.contains(escaped) or questions_json.contains(escaped)) {
				return Err(UnusedImage(reference))
			}
		}

		assets =
			if request.images.is_empty() {
				[]
			} else {
				[("assets", JsonText.object(request.images.map(|attached| (attached.0, attached.1.to_json()))))]
			}

		Ok(
			JsonText.object(
				[("model", JsonText.str(request.model.to_str())), ("state", request.state_json)]
					.concat(assets)
					.concat([("questions", questions_json)]),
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

# Images. Shape follows the first request example at https://docs.typesafe.ai/images.md.
photo : Image
photo = Image.jpg([0xFF, 0xD8, 0xFF])

mug : Question
mug = Question.box("the coffee mug in `photo`")

expect Request.new(Model.latest, "", [("mug", mug)]).with_state({ photo: "6e1d0b7c-kitchen" }).with_image("6e1d0b7c-kitchen", photo).to_json() == Ok("{\"model\":\"jev-latest\",\"state\":{\"photo\":\"6e1d0b7c-kitchen\"},\"assets\":{\"6e1d0b7c-kitchen\":{\"type\":\"image\",\"format\":\"jpg\",\"data_base64\":\"/9j/\"}},\"questions\":{\"mug\":{\"type\":\"box\",\"instructions\":\"the coffee mug in `photo`\"}}}")

# A reference may sit in the state text or inside a question instead.
expect Request.new(Model.latest, "ref-1", [("a", billing)]).with_image("ref-1", photo).to_json().is_ok()
expect Request.new(Model.latest, "x", [("same", Question.noul("Is this the same dog as ref-2?"))]).with_image("ref-2", photo).to_json().is_ok()

expect Request.new(Model.latest, "x", [("a", billing)]).with_image("ref-1", photo).to_json() == Err(UnusedImage("ref-1"))
expect Request.new(Model.latest, "ref-1", [("a", billing)]).with_image("ref-1", photo).with_image("ref-1", photo).to_json() == Err(DuplicateImage("ref-1"))
expect Request.new(Model.latest, "x", [("a", billing)]).with_image("  ", photo).to_json() == Err(BlankImageReference)
expect Request.new(Model.latest, "x", [("mug", mug)]).to_json() == Err(BoxWithoutImage("mug"))

expect Request.new(Model.latest, "x", [("a", billing)]).uses_images() == False
expect Request.new(Model.latest, "ref-1", [("a", billing)]).with_image("ref-1", photo).uses_images() == True
expect Request.new(Model.latest, "x", [("mug", mug)]).uses_images() == True
