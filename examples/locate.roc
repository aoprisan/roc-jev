## Find something in a picture with a box question, on basic-cli.
##
##     roc examples/locate.roc photo.jpg "the coffee mug"
##
## With TYPESAFE_API_KEY set it calls the live API; without it, it answers from
## the package's mock. Images are experimental in the API: PNG or JPEG, 280 to
## 1568 pixels on each side.
app [main!] {
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	jev: "../src/main.roc",
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
}

import pf.Env
import pf.Http
import pf.OsStr
import pf.Path
import pf.Stdout
import http.Request as HttpRequest
import http.Response as HttpResponse
import jev.Api
import jev.Decision
import jev.Image
import jev.Mock
import jev.Model
import jev.Question
import jev.Request
import jev.Response

main! : List(OsStr) => Try({}, _)
main! = |args| {
	file = args.get(0) ? |_| Usage("locate.roc <image.png|image.jpg> <what to find>")
	target = match args.get(1) {
		Ok(arg) => arg.to_str_try() ? |_| TargetIsNotText
		Err(_) => "the main subject"
	}

	path = Path.from_os_str(file)
	bytes = path.read_bytes!()?
	image = if (path.display().ends_with(".png")) Image.png(bytes) else Image.jpg(bytes)

	# The reference stands for the image wherever it is written. Use a fresh,
	# unguessable one per image in real code.
	reference = "locate-example-image-1"
	questions = [
		("where", Question.box("${target} in `picture`")),
		("present", Question.noul("Is ${target} visible in `picture`?")),
	]
	request = Request.new(Model.latest, "", questions).with_state({ picture: reference }).with_image(reference, image)
	body = request.to_json()?

	response = match Env.var_str!("TYPESAFE_API_KEY") {
		Ok(api_key) => ask!(api_key, body)?
		Err(_) => {
			Stdout.line!("TYPESAFE_API_KEY is not set: answering from the mock.")?
			Mock.answer_with(questions, [("where", Box({ top: 0.25, bottom: 0.82, left: 0.44, right: 0.84 }))])?
		}
	}

	# A box answer is always a box, so ask whether the target is there at all.
	match Decision.gate(response.noul("present")?, 0.8) {
		Fail => Stdout.line!("${target}: not in the picture")?
		_ => {
			box = response.box("where")?
			Stdout.line!("${target}: left ${box.left.to_str()}, top ${box.top.to_str()}, right ${box.right.to_str()}, bottom ${box.bottom.to_str()} (fractions of width and height)")?
		}
	}
	Ok({})
}

ask! : Str, Str => Try(Response, _)
ask! = |api_key, body| {
	base_url = Env.var_str!("TYPESAFE_BASE_URL") ?? Api.base_url
	var $request = HttpRequest.from_method(POST).with_uri(Api.system_one_url_at(base_url)).with_body(body.to_utf8()).with_timeout(TimeoutMilliseconds(30_000))
	for header in Api.headers_with_images(api_key) {
		$request = $request.add_header(header.0, header.1)
	}
	http_response = Http.send!($request, {}) ? |err| RequestFailed(err)
	text = Str.from_utf8(HttpResponse.body(http_response)) ? |_| ResponseIsNotUtf8
	Response.from_http(HttpResponse.status(http_response), text)
}
