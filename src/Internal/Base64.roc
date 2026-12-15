# Standard base64 (RFC 4648 section 4): `+/` alphabet, `=` padding, no line
# breaks. This is the encoding the API requires for `data_base64`.
Base64 :: [].{
	encode : List(U8) -> Str
	encode = |bytes| {
		var $out = List.with_capacity((bytes.len() + 2) // 3 * 4)
		for chunk in bytes.chunks_of(3) {
			b0 = (chunk.get(0) ?? 0).to_u32()
			b1 = (chunk.get(1) ?? 0).to_u32()
			b2 = (chunk.get(2) ?? 0).to_u32()
			n = b0 * 65536 + b1 * 256 + b2
			$out = $out.append(symbol(n // 262144)).append(symbol(n // 4096 % 64))
			$out = $out.append(if (chunk.len() > 1) symbol(n // 64 % 64) else '=')
			$out = $out.append(if (chunk.len() > 2) symbol(n % 64) else '=')
		}
		Str.from_utf8_lossy($out)
	}
}

alphabet : List(U8)
alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".to_utf8()

symbol : U32 -> U8
symbol = |index| alphabet.get(index.to_u64()) ?? '='

# Test vectors: RFC 4648 section 10.
expect ["", "f", "fo", "foo", "foob", "fooba", "foobar"].map(|text| Base64.encode(text.to_utf8())) == ["", "Zg==", "Zm8=", "Zm9v", "Zm9vYg==", "Zm9vYmE=", "Zm9vYmFy"]

# Every 6-bit value, including the two symbols outside letters and digits.
expect Base64.encode([0xFB, 0xFF, 0xBF]) == "+/+/"
expect Base64.encode([0x00, 0x00, 0x00]) == "AAAA"
expect Base64.encode([0xFF]) == "/w=="
