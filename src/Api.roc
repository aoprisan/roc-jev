## Where and how to send a request. The package never reads the environment or
## touches the network: your app supplies the key and moves the bytes.
##
## Endpoint and headers follow typesafe-ai/typesafe-sdk-python @ 023fdc9
## (`constants.py`, `_core/constants.py`, `_core/transport.py`).
Api :: [].{

	## TypeSafe's own API host.
	base_url : Str
	base_url = "https://api.typesafe.ai"

	## The System One endpoint on TypeSafe's host. Send the request body here
	## with `POST`.
	system_one_url : Str
	system_one_url = "https://api.typesafe.ai/v1/systemone"

	## The System One endpoint under another base URL, such as a gateway or a
	## local stub. A trailing `/` on the base is ignored.
	system_one_url_at : Str -> Str
	system_one_url_at = |base| "${base.drop_suffix("/")}/v1/systemone"

	## The headers for a request, as (name, value) pairs. Pass the key in; read
	## it from `TYPESAFE_API_KEY` in your app and never log the result.
	headers : Str -> List((Str, Str))
	headers = |api_key| [
		("Authorization", "Bearer ${api_key}"),
		("Content-Type", "application/json"),
		("Accept", "application/json"),
	]

	## The headers for a request that carries an image or a box question
	## (`Request.uses_images`): [Api.headers] plus the opt-in the API requires
	## while images are experimental.
	##
	## Source: https://docs.typesafe.ai/images.md#turning-on-images (read 2026-12-15).
	headers_with_images : Str -> List((Str, Str))
	headers_with_images = |api_key| Api.headers(api_key).append(("TypeSafe-Danger-Zone-Images", "true"))
}

expect Api.headers_with_images("k") == Api.headers("k").append(("TypeSafe-Danger-Zone-Images", "true"))
expect Api.system_one_url == "${Api.base_url}/v1/systemone"
expect Api.system_one_url_at("http://127.0.0.1:8080/") == "http://127.0.0.1:8080/v1/systemone"
expect Api.system_one_url_at(Api.base_url) == Api.system_one_url
expect Api.headers("k") == [("Authorization", "Bearer k"), ("Content-Type", "application/json"), ("Accept", "application/json")]
