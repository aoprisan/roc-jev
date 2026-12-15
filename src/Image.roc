import Internal/Base64 as Base64
import Internal/JsonText as JsonText

## An image to send with a request (see `Request.with_image`).
##
## Images are experimental in the API ("dreamer-ready"): the request format,
## answers and limits can change between Jev releases. The API accepts PNG and
## JPEG stills, 280 to 1568 pixels on each side and at most 16 MiB per file.
## Source: https://docs.typesafe.ai/images.md (read 2026-12-15).
Image :: { format : Str, data_base64 : Str }.{

	## A PNG image from its file bytes.
	png : List(U8) -> Image
	png = |bytes| { format: "png", data_base64: Base64.encode(bytes) }

	## A JPEG image from its file bytes.
	jpg : List(U8) -> Image
	jpg = |bytes| { format: "jpg", data_base64: Base64.encode(bytes) }

	## A PNG image that is already base64-encoded: standard alphabet, `=`
	## padding, no line breaks and no `data:` prefix.
	png_base64 : Str -> Image
	png_base64 = |encoded| { format: "png", data_base64: encoded }

	## A JPEG image that is already base64-encoded, under the same rules as
	## [Image.png_base64].
	jpg_base64 : Str -> Image
	jpg_base64 = |encoded| { format: "jpg", data_base64: encoded }

	## The image as an entry of the request's `assets` map.
	to_json : Image -> Str
	to_json = |image|
		JsonText.object([
			("type", JsonText.str("image")),
			("format", JsonText.str(image.format)),
			("data_base64", JsonText.str(image.data_base64)),
		])
}

# Shape: the `assets` example at https://docs.typesafe.ai/images.md,
# {"type": "image", "format": "jpg", "data_base64": "/9j/4AAQSkZJRg..."}
expect Image.jpg([0xFF, 0xD8, 0xFF]).to_json() == "{\"type\":\"image\",\"format\":\"jpg\",\"data_base64\":\"/9j/\"}"
expect Image.png("foo".to_utf8()).to_json() == "{\"type\":\"image\",\"format\":\"png\",\"data_base64\":\"Zm9v\"}"
expect Image.png_base64("Zm9v").to_json() == Image.png("foo".to_utf8()).to_json()
expect Image.jpg_base64("/9j/").to_json() == Image.jpg([0xFF, 0xD8, 0xFF]).to_json()
