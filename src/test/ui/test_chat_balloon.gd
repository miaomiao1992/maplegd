## Chat balloons (ui/chat_balloon.gd): wrapping, width, and where the balloon sits over its speaker.
extends "res://test/fixtures/cw_test.gd"

## A plain body, head, face and hair: enough for an avatar with a height.
const PLAIN_LOOK: Array = [["", 2000], ["", 12000], ["Face", 20000], ["Hair", 30000]]


## A word wider than a line stays whole, and the balloon widens for it (by choice, as for the chat log).
func test_a_long_word_stays_whole() -> void:
	var style: ChatBalloonStyleData = Assets.chat_balloon("0")
	var text: String = "Congratulations on becoming a Citizen of Honor of our town."
	var width: int = style.get_part("n").texture.get_width() * ChatBalloon.MAX_COLUMNS
	var lines: PackedStringArray = ChatBalloon.wrap_lines(style, text, width)
	assert_eq(lines[0], "Congratulations")
	assert_eq(" ".join(lines), text, "every word whole")
	var composed: Dictionary = ChatBalloon.compose(style, text)
	assert_false(composed.is_empty())


## A word running past the line breaks before it, even with a space after it (live: a Cloy balloon).
func test_an_overflowing_word_goes_to_the_next_line() -> void:
	var style: ChatBalloonStyleData = Assets.chat_balloon("npc")
	var width: int = style.get_part("n").texture.get_width() * ChatBalloon.MAX_COLUMNS
	var lines: PackedStringArray = ChatBalloon.wrap_lines(
		style,
		"Do you have any questions about pets? Ask me anything!",
		width,
	)
	assert_eq(lines, PackedStringArray(["Do you have", "any questions", "about pets?", "Ask me", "anything!"]))


## A balloon over an avatar keeps to the top of its head: lying down lowers the head, so the balloon follows it
## down instead of staying where the character stood.
func test_a_balloon_follows_its_avatars_height() -> void:
	var style: ChatBalloonStyleData = Assets.chat_balloon("0")
	var speaker := Node2D.new()
	add_child_autofree(speaker)
	var avatar := Avatar.new()
	speaker.add_child(avatar)
	avatar.wear(PLAIN_LOOK)
	avatar.show_action(avatar.stand_action, false)
	var standing: int = avatar.get_height()
	var balloon: ChatBalloon = ChatBalloon.show_over(speaker, style, "Hello", speaker, Vector2i.ZERO, 5000.0, avatar)
	assert_not_null(balloon)
	await wait_process_frames(2)
	assert_eq(balloon.global_position.y, float(-standing), "over the standing head")
	avatar.show_action(&"prone", false)
	var lying: int = avatar.get_height()
	assert_lt(lying, standing, "precondition: lying down is lower than standing")
	await wait_process_frames(2)
	assert_eq(balloon.global_position.y, float(-lying), "and it comes down with the head")
