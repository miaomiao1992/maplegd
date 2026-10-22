## Grendel the Really Old, the Magician Instructor (Magic Library, Ellinia; CW script "magician_313"). A new
## Magician gets a Beginner's Wooden Wand (docs/roadmap/cw-systems.md §4).
extends FirstJobInstructor


func _init() -> void:
	job = 200
	starting_item = 1372008
	greeting = "You wish to become a #bMagician#k? Magicians draw on the power of the mind to cast spells. Their " \
			+ "bodies are frail, but their magic can strike many monsters at once."
	too_low = "Hmm... you are still too inexperienced. Come back when you have reached #blevel 10#k."
	offer = "Once you become a Magician, you cannot change your mind. Do you want to become a #bMagician#k?"
	advanced = PackedStringArray([
		"You are now a #bMagician#k. Your Max HP and MP have grown, and you have #bSP#k to spend in your " \
				+ "#bSkill#k window.",
		"Take this #b#t1372008##k as well. Keep studying, and come back to me when you reach #blevel 30#k.",
	])
	declined = "Think it over carefully. The path of magic will still be here."
	own_class = "Keep studying, #h0#. Magic rewards patience."
	other_class = "You have already chosen your path. An old man like me has nothing more to teach you."
