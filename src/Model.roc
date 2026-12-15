## Which Jev model answers a request.
##
## TypeSafe publishes moving aliases; the response reports the concrete model
## that actually answered (see `Response.model`). Pin a version with
## [Model.named] once you have read its id from `GET /v1/models`.
Model :: { id : Str }.{

	## The alias `jev-latest`: the current general-purpose model. It moves when
	## TypeSafe promotes a new version.
	##
	## Source: `DEFAULT_MODEL` in typesafe-ai/typesafe-sdk-python @ 023fdc9.
	latest : Model
	latest = { id: "jev-latest" }

	## The alias `jev-preview`: the next version, before it becomes `latest`.
	preview : Model
	preview = { id: "jev-preview" }

	## Any model id, for a pinned version (`Model.named("jev-1.13")`) or a
	## gateway's own naming (`Model.named("typesafe/jev-1.13")`).
	named : Str -> Model
	named = |id| { id: id }

	## The id sent in the request's `model` field.
	to_str : Model -> Str
	to_str = |model| model.id
}

expect Model.latest.to_str() == "jev-latest"
expect Model.preview.to_str() == "jev-preview"
expect Model.named("jev-1.13").to_str() == "jev-1.13"
