## Trainer Bartos, at the start of the Pet-Walking Road (CW script "trainer_bartos_222"): a menu, about the road (a
## Yes / No on training the pet, Yes giving his letter for the obstacle course) or a word from Mar the Fairy (CW does
## pet revival with the Water of Life alone, so he calls it a lie). The menu, the question, both answers and the Mar
## the Fairy line are CW's (the user's live screenshots, 2026-11-02; docs/dialogue/222.md); the lines with the letter
## already held and with a full Etc tab follow Nexon's "pet_lifeitem" (OpenMG v12 Scripts/victoria2.s, translated;
## TODO_DIALOG).
extends NpcScript

const LETTER: int = 4031035
const FROD: int = 223
const MAR_THE_FAIRY: int = 317
const MENU: String = (
	"Do you have any business with me?\r\n#L0##bPlease tell me about this place.#l\r\n"
	+ "#L1#I'm here through a word from #p%d#...#l#k" % MAR_THE_FAIRY
)
const QUESTION: String = (
	"This is the road where you can go take a walk with your pet. You can just walk around with it, or you can train "
	+ "your pet to go through the obstacles here. If you aren't too close with your pet yet, that may present a "
	+ "problem, as it will not follow your commands as much... So what do you think? Wanna train your pet?"
)
const DECLINED: String = "Hmmm...too busy to do it right now? If you feel like doing it, though, come back and find me."
const LETTER_GIVEN: String = (
	"Ok, here's the letter. He wouldn't know I sent you if you just went there straight, so go through the obstacles "
	+ "with your pet, go to the very top, and then talk to #p%d# to give him the letter. It won't be hard if you pay "
	% FROD
	+ "attention to your pet while going through the obstacles. Good luck!"
)
const NOT_FROM_MAR: String = (
	"Hey, are you sure you've met #b#p%d##k? Don't lie to me if you've never met her before, because it's obvious. "
	% MAR_THE_FAIRY
	+ "That wasn't even a good lie!!"
)


func talk() -> void:
	match await ask_menu(MENU):
		0:
			await _about_the_road()
		1:
			await say(NOT_FROM_MAR)


## The pet training offer; Next on its last page ends the chat (the live screenshots end there).
func _about_the_road() -> void:
	if count_item(LETTER) > 0:
		await say(
			todo(
				"Take that letter, jump over the obstacles with your pet and bring the letter to my brother "
				+ "#p%d#. Give him the letter and something good will happen to your pet." % FROD
			)
		)
		return
	var answer: int = await ask_yes_no(QUESTION)
	if answer == NO:
		await say(DECLINED, false, true)
	elif answer == YES:
		if not give_item(LETTER):
			await say(
				todo(
					"Your Etc. inventory is full! I can't give you the letter unless there's room in your "
					+ "inventory. Free up a slot and then talk to me."
				)
			)
			return
		await say(LETTER_GIVEN, false, true)
