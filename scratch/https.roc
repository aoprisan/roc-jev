## Recon: HTTPS POST with auth headers and a JSON body, key from the environment.
app [main!] {
	http: "https://github.com/roc-lang/http/releases/download/1.0.0/6ZUwqYhCS8PU9Mo6MF7oV82ET2o7KYb57CLKDq4cq4sS.tar.zst",
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
}

import pf.OsStr
import pf.Env
import pf.Http
import pf.Stdout
import http.Request
import http.Response

main! : List(OsStr) => Try({}, _)
main! = |_args| {
	key = Env.var_str!("TYPESAFE_API_KEY") ?? "no-key"
	request =
		Request.from_method(POST)
			.with_uri("https://example.com/v1/answer")
			.add_header("Authorization", "Bearer ${key}")
			.add_header("Content-Type", "application/json")
			.with_body("{\"ping\":true}".to_utf8())
			.with_timeout(TimeoutMilliseconds(5000))
	response = Http.send!(request, {}) ? |err| SendFailed(err)
	Stdout.line!("status ${U16.to_str(Response.status(response))}, ${U64.to_str(Response.body(response).len())} bytes")?
	Ok({})
}
