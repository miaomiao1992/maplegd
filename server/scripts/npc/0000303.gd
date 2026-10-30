## Francois, Ellinia's tailor and the Tailoring master (CW script "francois_303"). Once the apprenticeship (quest 80014)
## is done, the tailoring questions menu and its five answers are CW's (the user's live screenshots, 2026-10-30;
## docs/dialogue/303.md); before it Francois says the String line ([CraftingMaster]).
extends CraftingMaster


func _init() -> void:
	done_quest = 80014
	prompt = (
		"You have been keeping up with your tailoring, haven't you? If there's anything you're curious about, go ahead "
		+ "and ask."
	)
	questions = [
		"What exactly is tailoring?",
		"How do I level up my tailoring skill?",
		"How do I obtain materials for tailoring?",
		"Tell me about the Sewing Machine.",
		"Tell me about Armor Crafting Catalyst.",
	]
	answers = [
		(
			"Tailoring is the skill of crafting delicate cloth armor from processed fibers. You could say it's where "
			+ "practicality and beauty meet."
		),
		(
			"If you wish to raise your tailoring level, the basics are simple: keep crafting and build experience "
			+ "through steady practice. There's no surer path than repetition when mastering a craft. From time to "
			+ "time, helping the townsfolk may also grant you a share of their knowledge."
		),
		(
			"Most fibers needed for tailoring can be obtained by defeating monsters. You may also receive them as "
			+ "rewards for helping the townsfolk. Some materials can even be obtained through enchanting techniques. "
			+ "And if all that sounds like too much trouble, purchasing them from other adventurers is always an option."
		),
		(
			"To create anything using production skills, you'll need the proper tools. For Tailoring, the #bSewing "
			+ "Machine#k is essential. Remember this well--on Victoria Island, the only place where you can use a "
			+ "Sewing Machine is here in Ellinia."
		),
		(
			"You've already heard about Armor Crafting Catalyst, have you? Hmph. Such initiative isn't bad. The Armor "
			+ "Crafting Catalyst is a special item that can alter equipment's abilities when used during crafting. It's "
			+ "highly unstable, so the results may disappoint you at times--but if handled properly, it could create "
			+ "something beyond your expectations."
		),
	]
