## The pad family from its name names the quick slot's triggers (a clone addition).
extends "res://test/fixtures/cw_test.gd"


func test_pad_names_give_their_family() -> void:
	var cases: Dictionary[String, ControllerInput.PadFamily] = {
		"Xbox Series Controller": ControllerInput.PadFamily.XBOX,
		"PS5 Controller": ControllerInput.PadFamily.PLAYSTATION,
		"PS4 Controller": ControllerInput.PadFamily.PLAYSTATION,
		"DualSense Wireless Controller": ControllerInput.PadFamily.PLAYSTATION,
		"Nintendo Switch Pro Controller": ControllerInput.PadFamily.SWITCH,
		"Nintendo Switch Joy-Con (L/R)": ControllerInput.PadFamily.SWITCH,
		# A lone Joy-Con has too few buttons to play with; it is named like any other Switch pad.
		"Nintendo Switch Joy-Con (L)": ControllerInput.PadFamily.SWITCH,
		"Generic USB Joystick": ControllerInput.PadFamily.XBOX,
	}
	for pad_name: String in cases:
		assert_eq(ControllerInput.get_family(pad_name), cases[pad_name], pad_name)
	assert_eq(ControllerInput.TRIGGER_NAMES[ControllerInput.PadFamily.PLAYSTATION], ["L2", "R2"])
