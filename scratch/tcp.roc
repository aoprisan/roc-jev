## Recon: TCP client with connect and I/O timeouts, exact-length binary reads,
## a monotonic clock and sleep (what Modbus TCP polling needs).
app [main!] {
	pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst",
}

import pf.OsStr
import pf.Tcp
import pf.Duration
import pf.Monotonic
import pf.Sleep
import pf.Stdout

main! : List(OsStr) => Try({}, _)
main! = |_args| {
	start = Monotonic.now!()
	conn = Tcp.connect!("127.0.0.1", 5020, { connect_timeout: Duration.seconds(1), io_timeout: Duration.millis(500) })?
	# Modbus TCP: read holding registers 0..1 from unit 1.
	conn.write_bytes!([0x00, 0x01, 0x00, 0x00, 0x00, 0x06, 0x01, 0x03, 0x00, 0x00, 0x00, 0x02])?
	header = conn.read_exactly!(7)?
	Sleep.millis!(10)?
	took = Monotonic.now!().since(start)
	Stdout.line!("got ${U64.to_str(header.len())} header bytes in ${Str.inspect(took)}")?
	Ok({})
}
