## Casey, the Master of MiniGame in Henesys Park (CW script "casey_228"): a menu of the mini-game rules (Omok, Match
## Cards) and of buying a mini-game set again for 1,000 mesos. The first set of each kind comes from her quests
## 80001 (Match Cards) and 80002-80007 (the six Omok sets); the clone offers the 1,000-meso set once its quest is
## completed. Every line is CW's (the user's live screenshots, 2026-11-02; docs/dialogue/228.md) except the refusal
## before the quest is done, which isn't recorded (TODO_DIALOG).
extends NpcScript

const PRICE: int = 1000
## The Omok sets, in the menu's order; set i comes from quest OMOK_QUEST + i.
const OMOK_SETS: Array[int] = [4080000, 4080001, 4080002, 4080003, 4080004, 4080005]
const OMOK_QUEST: int = 80002
const MATCH_CARDS: int = 4080100
const MATCH_CARDS_QUEST: int = 80001
const MENU: String = (
	"Hey, you look like you need a breather from all that hunting. You should be enjoying the life, just like I am. "
	+ "Well, if you have a couple of items, I can make a trade with you for an item you can play minigames with. "
	+ "Now...what can I do for you?\r\n#L0##bExplain to me what the minigames are about.#l\r\n"
	+ "#L1#Get a Minigame Set Item#l#k"
)
const RULES_MENU: String = (
	"You want to learn more about the mini-games? Awesome! Ask me anything. Which mini-game do you want to know more "
	+ "about?\r\n#L0##bOmok#l\r\n#L1#Match Cards#l#k"
)
const SET_MENU: String = (
	"You want to get the mini-game item? Mini-games aren't something you can just go ahead and play right off the "
	+ "bat. You'll need a specific set of items for a specific mini-game. Which mini-game item do you want to get?"
	+ "\r\n#L0##bOmok Set#l\r\n#L1#Match Card Set#l#k"
)
const OMOK_MENU: String = "What kind of Omok Set item do you want?"
const ROOM_PAGE: String = (
	"Enter the room, and when you're ready to play, click on #bReady#k. Once the visitor clicks on #bReady#k, the "
	+ "owner of the room can press #bStart#k to start the game. If an unwanted visitor walks in, and you don't want "
	+ "to play with that person, the owner of the room has the right to kick the visitor out of the room. There will "
	+ "be a square box with x written on the right of that person. Click on that for a cold goodbye, ok?"
)
const LEAVING_PAGE: String = (
	"Once the game is over, and the next game starts, the loser will go first. Oh, and you can't leave in the middle "
	+ "of the game. If you do, you may need to request either a #bforfeit, or a tie#k. Of course, if you request a "
	+ "forfeit, you'll lose the game, so be careful of that. And if you click on \"Leave\" in the middle of the game "
	+ "and call to leave after the game, you'll leave the room right after the game is over, so this will be a much "
	+ "more useful way to leave."
)
const OMOK_RULES: Array[String] = [
	(
		"Here are the rules to the game of Omok. Listen carefully. Omok is a game where you and your opponent take "
		+ "turns laying a piece on the table until someone finds a way to lay 5 consecutive pieces in a line, be it "
		+ "horizontal, diagonal or vertical. That person will be the winner. For starters, only players with an "
		+ "#bOmok Set#k can open a game room."
	),
	ROOM_PAGE,
	(
		"When the first game starts, #bthe room owner goes first#k. Be aware that you'll be given a time limit, and "
		+ "you may lose your turn if you don't make your move on time. Normally, 3 x 3 is not allowed, but if there "
		+ "comes a point that it's absolutely necessary to put your piece there or face a game over, then you can put "
		+ "it there. 3 x 3 is allowed as the last line of defense! Oh, and it won't count if it's #r6 or 7 straight#k. "
		+ "Only 5!"
	),
	(
		"If you know your back is against the wall, you can request a #bRedo#k. If the opponent accepts your "
		+ "request, then the opponent's last move, along with yours, will be canceled out. If you ever feel the need "
		+ "to go to the bathroom, or take an extended break, you can request a #btie#k. The game will end in a tie if "
		+ "the opponent accepts the request. This may be a good way to keep your friendship intact with your buddy."
	),
	LEAVING_PAGE,
]
const MATCH_CARDS_RULES: Array[String] = [
	(
		"Here are the rules to the game of Match Cards. Listen carefully. Match Cards is just like it sounds, finding "
		+ "a matching pair among the cards laid on the table. When all the matching pairs are found, then the player "
		+ "with more matching pairs will win the game. Just like Omok, you'll need a #bSet of Match Cards#k to open "
		+ "the game room."
	),
	ROOM_PAGE,
	(
		"Oh, and unlike Omok, on Match Cards, when you create the game room, you'll need to set your game on the "
		+ "number of cards you'll use for the game. There are 3 modes available, 3x4, 4x5, and 5x6, which will "
		+ "require 12, 20, and 30 cards. Remember, though, you won't be able to change it up once the room is open, "
		+ "so if you really wish to change it up, you may have to close the room and open another one."
	),
	(
		"When the first game starts, #bthe room owner goes first#k. Be aware that you'll be given a time limit, and "
		+ "you may lose your turn if you don't make your move in time. When you find a matching pair on your turn, "
		+ "you'll get to keep your turn, as long as you keep finding a pair of matching cards. Use your memorizing "
		+ "skills for a devastating combo of turns."
	),
	(
		"If you and your opponent have the same number of matched pairs, then whoever had a longer streak of matched "
		+ "pairs will win. If you ever feel the need to go to the bathroom, or take an extended break, you can "
		+ "request a #btie#k. The game will end in a tie if the opponent accepts the request. This may be a good way "
		+ "to keep your friendship with your buddy intact."
	),
	LEAVING_PAGE,
]
const OFFER: String = (
	"You seem to want that #t%d# again, don't you? Fine, I'll let you buy the #t%d# for 1,000 Mesos, as a special "
	+ "offer. What do you say? Will you truly buy it?"
)
const BOUGHT: String = (
	"Here is your #t%d#. You can open a mini-game room where you like and enjoy it with others. If you achieve a high "
	+ "score, something magnificent just might happen. I'll be cheering you on from here, so give it your best shot."
)
const DECLINED: String = "Yes, just let me know whenever you need it."
const CANNOT_BUY: String = (
	"Please check and see if you have an empty slot available in your use inventory, and if you have at least "
	+ "#r1,000#k mesos with you."
)


func talk() -> void:
	match await ask_menu(MENU):
		0:
			match await ask_menu(RULES_MENU):
				0:
					await say_pages(OMOK_RULES)
				1:
					await say_pages(MATCH_CARDS_RULES)
		1:
			match await ask_menu(SET_MENU):
				0:
					var choice: int = await ask_menu(_get_omok_menu())
					if choice >= 0 and choice < OMOK_SETS.size():
						await _sell(OMOK_SETS[choice], OMOK_QUEST + choice)
				1:
					await _sell(MATCH_CARDS, MATCH_CARDS_QUEST)


## The Omok sets with their price, in blue.
func _get_omok_menu() -> String:
	var text: String = OMOK_MENU
	for index: int in OMOK_SETS.size():
		text += "\r\n#L%d#%s#t%d# (1,000 Mesos)#l" % [index, "#b" if index == 0 else "", OMOK_SETS[index]]
	return text + "#k"


## Offers [param item_id] for 1,000 mesos once [param quest_id] (the quest making the first one) is completed. The
## pages after the answer have Next, which ends the chat (the live screenshots end there).
func _sell(item_id: int, quest_id: int) -> void:
	if get_quest_state(quest_id) != QuestRecords.State.COMPLETED:
		await say(todo("You'll have to make your first one with me before I can sell you another."))
		return
	var answer: int = await ask_yes_no(OFFER % [item_id, item_id])
	if answer == NO:
		await say(DECLINED, false, true)
	elif answer == YES:
		if exchange(PRICE, [], item_id):
			await say(BOUGHT % item_id, false, true)
		else:
			await say(CANNOT_BUY, false, true)
