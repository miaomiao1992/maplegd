## Chat balloons (ui/chat_balloon.gd): wrapping and width.
extends "res://test/fixtures/cw_test.gd"


## A word wider than a line stays whole, and the balloon widens for it (the user, 2026-10-30: "Congratulation / s").
func test_a_long_word_stays_whole() -> void:
	var style: ChatBalloonStyleData = Assets.chat_balloon("0")
	var text: String = "Congratulations on becoming a Citizen of Honor of our town."
	var width: int = style.get_part("n").texture.get_width() * ChatBalloon.MAX_COLUMNS
	var lines: PackedStringArray = ChatBalloon.wrap_lines(style, text, width)
	assert_eq(lines[0], "Congratulations")
	assert_eq(" ".join(lines), text, "every word whole")
	var composed: Dictionary = ChatBalloon.compose(style, text)
	assert_false(composed.is_empty())


## A word running past the line breaks before it, even with a space after it (the user's live Cloy balloon,
## 2026-11-02).
func test_an_overflowing_word_goes_to_the_next_line() -> void:
	var style: ChatBalloonStyleData = Assets.chat_balloon("npc")
	var width: int = style.get_part("n").texture.get_width() * ChatBalloon.MAX_COLUMNS
	var lines: PackedStringArray = ChatBalloon.wrap_lines(
		style,
		"Do you have any questions about pets? Ask me anything!",
		width,
	)
	assert_eq(lines, PackedStringArray(["Do you have", "any questions", "about pets?", "Ask me", "anything!"]))
