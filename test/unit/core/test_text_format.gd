## TextFormat (core/text_format.gd, c280e41): grouped digits, text cut to a
## width with an ellipsis (the plain, client-trailing-strip and trimmed
## variants) and the "YYYY-MM-DD hh:mm" date. Widths use the game's 12 px
## Arial bitmap font, so the cut points are the ones players see.
extends "res://test/fixtures/cw_test.gd"

const FONT_PATH: String = "res://assets_cw/ui/fonts/arial_12.fnt"
const SIZE: int = 12

var font: Font


func before_all() -> void:
	super()
	font = load(FONT_PATH) as Font


func test_group_digits() -> void:
	assert_eq(TextFormat.group_digits(0), "0")
	assert_eq(TextFormat.group_digits(999), "999")
	assert_eq(TextFormat.group_digits(1000), "1,000")
	assert_eq(TextFormat.group_digits(97097), "97,097")
	assert_eq(TextFormat.group_digits(1234567), "1,234,567")
	assert_eq(TextFormat.group_digits(-1234), "-1,234")
	assert_eq(TextFormat.group_digits(-999), "-999")


func test_text_that_fits_or_has_no_font_is_kept() -> void:
	var text: String = "Maple"
	assert_eq(TextFormat.cut_to_width(text, font, SIZE, 1000.0), text)
	assert_eq(TextFormat.cut_to_width(text, null, SIZE, 1.0), text)
	assert_eq(TextFormat.cut_to_width_trimmed(text, null, SIZE, 1.0), text)
	assert_eq(TextFormat.text_width(null, text, SIZE), 0.0)


func test_cut_to_width_fits_with_the_ellipsis() -> void:
	var text: String = "Olaf's Second Training"
	var width: float = TextFormat.text_width(font, "Olaf's Sec...", SIZE)
	var cut: String = TextFormat.cut_to_width(text, font, SIZE, width)
	assert_eq(cut, "Olaf's Sec...")
	assert_lte(TextFormat.text_width(font, cut, SIZE), width)
	# At least one character stays, even when nothing fits.
	assert_eq(TextFormat.cut_to_width(text, font, SIZE, 1.0), "O...")
	# An empty ellipsis just cuts (so more characters fit).
	assert_eq(TextFormat.cut_to_width(text, font, SIZE, width, ""), "Olaf's Seco")


## The client's Font::TruncateWithEllipsis: the rest may be cut to nothing,
## and its trailing whitespace goes before the ellipsis is added.
func test_cut_to_width_strip_trailing() -> void:
	var text: String = "Olaf's Second Training"
	var width: float = TextFormat.text_width(font, "Olaf's ...", SIZE)
	assert_eq(
		TextFormat.cut_to_width(text, font, SIZE, width, TextFormat.ELLIPSIS, true),
		"Olaf's...",
	)
	assert_eq(TextFormat.cut_to_width(text, font, SIZE, 1.0, TextFormat.ELLIPSIS, true), "...")


## Each try is trimmed at both ends before it's measured; when not even one
## character and the ellipsis fit, the first character alone is returned.
func test_cut_to_width_trimmed() -> void:
	var text: String = "Olaf's Second Training"
	var width: float = TextFormat.text_width(font, "Olaf's...", SIZE)
	assert_eq(TextFormat.cut_to_width_trimmed(text, font, SIZE, width), "Olaf's...")
	assert_eq(TextFormat.cut_to_width_trimmed(text, font, SIZE, 1.0), "O")


func test_cut_points_snapshot() -> void:
	var text: String = "Nina and Sen's Dinner Menu"
	var table: Array = []
	for width: int in range(10, 140, 10):
		table.append(
			[
				width,
				TextFormat.cut_to_width(text, font, SIZE, width),
				TextFormat.cut_to_width(text, font, SIZE, width, TextFormat.ELLIPSIS, true),
				TextFormat.cut_to_width_trimmed(text, font, SIZE, width),
			]
		)
	assert_snapshot("core/text_format_cuts", table)


func test_date_time_is_utc_minutes() -> void:
	assert_eq(TextFormat.date_time(0), "1970-01-01 00:00")
	# 2026-10-26 15:56:04 UTC, seconds dropped.
	assert_eq(TextFormat.date_time(1793030164000), "2026-10-26 15:56")
	assert_eq(TextFormat.date_time(1793030164999), "2026-10-26 15:56")
