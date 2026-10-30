## Silas Irons, Perion's Smithing master (CW script "silas_irons_504"; new in CW). Once his apprenticeship (quest 80008)
## is done, his Smithing questions menu and its five answers are CW's (the user's live screenshots, 2026-10-30;
## docs/dialogue/504.md); before it he says his String line ([CraftingMaster]).
extends CraftingMaster


func _init() -> void:
	done_quest = 80008
	prompt = (
		"You've been keeping up with your smithing training, right? If you're curious about anything, feel free to "
		+ "ask."
	)
	questions = [
		"What exactly is Smithing?",
		"How can I level up my Smithing skill?",
		"How do I get materials for Smithing?",
		"Tell me about the Anvil.",
		"Tell me about Armor Crafting Catalyst.",
	]
	answers = [
		(
			"Smithing is a skill that lets you refine raw metal ore and craft various types of armor. When metal meets "
			+ "fire, it's almost like magic."
		),
		(
			"If you want to level up your Smithing skill, the basics are simple: keep crafting and building experience "
			+ "through practice. There's no better method than repetition when mastering a craft. Sometimes helping "
			+ "the townspeople may earn you bits of knowledge as well."
		),
		(
			"The ores needed for Smithing mostly come from defeating monsters. You can also receive materials as "
			+ "rewards for helping the townspeople. Some materials can be obtained through Weaponcrafting too. And if "
			+ "gathering feels like too much work, you can always purchase materials from other adventurers."
		),
		(
			"To craft items using your production skills, you'll need the proper tools. For Smithing, the #bAnvil#k is "
			+ "essential. Remember, in all of Victoria Island, this spot here in Perion is the only place where you can "
			+ "use one."
		),
		(
			"So you've already heard about Armor Crafting Catalysts? I like your enthusiasm. The Armor Crafting "
			+ "Catalyst is a special item that can alter equipment's stats when used during crafting. It's highly "
			+ "unstable, so sometimes the results can be disappointing--but if you're lucky and skillful, it might "
			+ "produce something far beyond your expectations."
		),
	]
