# Recon section 3: this file must FAIL `roc check` — the match forgets `Feature`.
Ticket : [Billing, Bug, Feature]

route : Ticket -> Str
route = |ticket|
	match ticket {
		Billing => "finance"
		Bug => "engineering"
	}

main! = |_args| {
	echo!(route(Bug))
	Ok({})
}
