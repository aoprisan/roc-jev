## Support-ticket triage on basic-cli. With TYPESAFE_API_KEY set it calls the
## live API; without it, it answers from the package's mock. Set
## TYPESAFE_BASE_URL to send the request to a gateway or a local stub instead.
##
##     roc examples/triage.roc "I was charged twice. Please help."
app [main!] {
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	jev: "../src/main.roc",
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
}

import pf.Env
import pf.Http
import pf.OsStr
import pf.Stdout
import http.Request as HttpRequest
import http.Response as HttpResponse
import jev.Api
import jev.Decision
import jev.Mock
import jev.Model
import jev.Question
import jev.Request
import jev.Response

Kind : [Billing, Bug, Feature, Other]

questions = [
	(
		"kind",
		Question.choice_described(
			"What is this support ticket about?",
			[
				(Billing, "Charges, refunds, invoices"),
				(Bug, "Something is broken"),
				(Feature, "A request for something new"),
				(Other, "Anything else"),
			],
		),
	),
	("urgency", Question.score("How urgent is this ticket?", ["Can wait", "This week", "Today"])),
	("abusive", Question.noul("Is this message abusive?")),
]

team : Kind -> Str
team = |kind|
	match kind {
		Billing => "finance"
		Bug => "engineering"
		Feature => "product"
		Other => "support"
	}

main! : List(OsStr) => Try({}, _)
main! = |args| {
	ticket = match args.first() {
		Ok(arg) => arg.to_str_try() ? |_| TicketIsNotText
		Err(_) => "I was charged twice this month. Please help."
	}

	body = Request.new(Model.latest, ticket, questions).to_json()?

	response = match Env.var_str!("TYPESAFE_API_KEY") {
		Ok(api_key) => ask!(api_key, body)?
		Err(_) => {
			Stdout.line!("TYPESAFE_API_KEY is not set: answering from the mock.")?
			Mock.answer_with(questions, [("urgency", Score(1.2)), ("abusive", Noul(0.02))])?
		}
	}

	kind = response.choice("kind")?
	urgency = response.score("urgency")?
	abusive = response.noul("abusive")?

	Stdout.line!("model:   ${response.model()}")?
	match Decision.classify(kind, 0.8) {
		Confident(value) => Stdout.line!("route:   ${team(value)}")?
		Unsure(value) => Stdout.line!("route:   support (unsure, best guess ${team(value)})")?
	}
	Stdout.line!("urgency: ${urgency.value.to_str()} of 2")?
	match Decision.gate(abusive, 0.9) {
		Pass => Stdout.line!("flag:    abusive")?
		Fail => {}
		Unsure => Stdout.line!("flag:    review for abuse")?
	}
	Ok({})
}

ask! : Str, Str => Try(Response, _)
ask! = |api_key, body| {
	base_url = Env.var_str!("TYPESAFE_BASE_URL") ?? Api.base_url
	var $request = HttpRequest.from_method(POST).with_uri(Api.system_one_url_at(base_url)).with_body(body.to_utf8()).with_timeout(TimeoutMilliseconds(10_000))
	for header in Api.headers(api_key) {
		$request = $request.add_header(header.0, header.1)
	}
	http_response = Http.send!($request, {}) ? |err| RequestFailed(err)
	text = Str.from_utf8(HttpResponse.body(http_response)) ? |_| ResponseIsNotUtf8
	Response.from_http(HttpResponse.status(http_response), text)
}
