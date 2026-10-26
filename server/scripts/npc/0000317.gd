## Mar the Fairy, in Ellinia (CW script "mar_the_pairy_317"), following the opening of Nexon's "pet_life" (OpenMG
## v12 Scripts/victoria2.s, translated). v83 revived dolls here with a Life Scroll; CW does it with the Water of Life
## alone ([WaterOfLifeScript]), so the second line points there (M). Lines tagged TODO_DIALOG.
extends NpcScript

const ELLINIA: int = 10002000


func talk() -> void:
	if await say(
		todo(
			"Nice to meet you! I'm #p%d#, and I study all kinds of spells here in #m%d#. I'm especially "
			% [npc_id, ELLINIA]
			+ "fascinated by the magic of life. The mystery without end, the mystery known as "
			+ "life... I'm trying to find out how to create life."
		),
		false,
		true,
	) != NEXT:
		return
	await say(
		todo("If your pet has turned back into a doll, pour a #b#t5180000##k on it and it will come back to " + "life."),
		true,
	)
