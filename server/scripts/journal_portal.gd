## A hidden script portal on the Adventurer's Journal trail (pt_600005-pt_600010, type 11; [AdventurerJournal]): it
## shows once its mark's quest is completed (reading the page) and its find isn't taken. Using it, the player finds
## the next page (the last portal the Mark of the Beta): the page held goes, the find comes as its "OBTAINED!" page
## shows, and the portal closes (its quest-ex record "1"). The lines are the user's live recordings (2026-10-29).
class_name JournalPortal
extends PortalScript

var quest_id: int = 0


func enter() -> void:
	refuse("")
	var character: ServerCharacter = session.character
	if (
		character.quests.get_state(quest_id) != QuestRecords.State.COMPLETED
		or AdventurerJournal.is_found(character.quests.ex, quest_id)
	):
		return
	var find := FindScript.new()
	find.quest_id = quest_id
	ServerNpcs.run_script(server, session, find, 0)


## The find's two pages in the player's words.
class FindScript:
	extends NpcScript

	## The mark's quest, which picks the find ([constant AdventurerJournal.FINDS]; the Mark of the Beta for 600010).
	var quest_id: int = 0


	func talk() -> void:
		# The player speaks on the right (live).
		param = NpcDialogs.PARAM_PLAYER_RIGHT
		var final: bool = not AdventurerJournal.FINDS.has(quest_id)
		var held: int = 2430052 if final else int(AdventurerJournal.FINDS[quest_id][0])
		var found: int = AdventurerJournal.MARK_OF_THE_BETA if final else int(AdventurerJournal.FINDS[quest_id][1])
		var find_line: String = (
			AdventurerJournal.FOUND_MARK % [found, found]
			if final
			else AdventurerJournal.FOUND_PAGE % [found, found, AdventurerJournal.FINDS[quest_id][2]]
		)
		var got_line: String = (
			AdventurerJournal.GOT_MARK % [found, found]
			if final
			else AdventurerJournal.obtained(AdventurerJournal.READ_PAGE % [found, found], found)
		)
		var taken: bool = false
		while true:
			if await say(find_line, false, true) != NEXT:
				return
			if not taken:
				if not give_item(found):
					await say(todo("Please make some room in your inventory first."))
					return
				take_item(held)
				get_character().quests.ex[quest_id] = "1"
				session.send_to_client(QuestPackets.quest_ex(quest_id, "1"))
				taken = true
			if await say(got_line, true, false) != PREV:
				return
