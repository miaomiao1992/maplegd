## A demo of every dialog type on the Henesys Regular Cab, until its real cab script (Phase 3 travel) replaces it.
extends NpcScript


func talk() -> void:
	if await say("Hello #h0#! You have #c2010000# #t2010000#.\r\n#i2010000#", false, true) != NEXT:
		return
	var pick: int = await ask_menu("Pick one:\r\n#b#L0# Mesos#l\r\n#L1# A number#l\r\n#L2# A name#l")
	if pick == 0 and await ask_yes_no("Want 100 mesos?") == YES:
		gain_mesos(100)
	elif pick == 1:
		var number: Variant = await ask_number("How many?", 5, 1, 10)
		if number != null:
			await say("You said %d." % number)
	elif pick == 2:
		var name: Variant = await ask_text("Your name?", "", 2, 12)
		if name != null:
			await say("Hi %s." % name)
