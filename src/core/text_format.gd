## Text formats shared by the UI and the server's scripts: grouped numbers, text cut to a width, dates.
class_name TextFormat
extends RefCounted

const ELLIPSIS: String = "..."


## [param value] with commas every three digits ("97,097", "-1,234"), as the client's FormatInt64Commas.
static func group_digits(value: int) -> String:
	var text: String = str(absi(value))
	var grouped: String = ""
	while text.length() > 3:
		grouped = "," + text.right(3) + grouped
		text = text.left(-3)
	return ("-" if value < 0 else "") + text + grouped


## [param text] cut to [param width] px in [param font] at [param font_size]: the whole text when it fits (or there
## is no font), else characters dropped from the end until the rest plus [param ellipsis] fits (at least one
## character stays), with [param ellipsis] added. An empty [param ellipsis] just cuts.
## [param strip_trailing] follows the client's Font::TruncateWithEllipsis instead: the text may be cut to nothing,
## and the trailing whitespace of what's left goes before the ellipsis is added (it's measured with it).
static func cut_to_width(
	text: String,
	font: Font,
	font_size: int,
	width: float,
	ellipsis: String = ELLIPSIS,
	strip_trailing: bool = false,
) -> String:
	if font == null or text_width(font, text, font_size) <= width:
		return text
	var keep: int = 0 if strip_trailing else 1
	var shown: String = text
	while shown.length() > keep and text_width(font, shown + ellipsis, font_size) > width:
		shown = shown.left(-1)
	if strip_trailing:
		shown = shown.strip_edges(false, true)
	return shown + ellipsis


## Like [method cut_to_width], but each try is trimmed of whitespace at both ends before it's measured. When not even
## one character plus [param ellipsis] fits, the first character alone is returned (no ellipsis).
static func cut_to_width_trimmed(
	text: String,
	font: Font,
	font_size: int,
	width: float,
	ellipsis: String = ELLIPSIS,
) -> String:
	if font == null or text_width(font, text, font_size) <= width:
		return text
	var shown: String = text
	while shown.length() > 1:
		shown = shown.left(-1)
		var cut: String = shown.strip_edges() + ellipsis
		if text_width(font, cut, font_size) <= width:
			return cut
	return shown


## [param unix_ms] (ms since the Unix epoch, UTC) as "YYYY-MM-DD hh:mm".
static func date_time(unix_ms: int) -> String:
	@warning_ignore("integer_division")
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(unix_ms / 1000)
	return "%d-%02d-%02d %02d:%02d" % [date["year"], date["month"], date["day"], date["hour"], date["minute"]]


## How wide [param text] is in [param font] at [param font_size] (0 without a font).
static func text_width(font: Font, text: String, font_size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if font != null else 0.0
