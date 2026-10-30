## Mr. Goldstein, the Buddy List Admin in Lith Harbor (CW script "goldstein_111"): 100,000 mesos for 5 more buddy
## slots, up to [constant ServerBuddies.MAX_CAPACITY] (100, as his line says). The lines are CW's (the user's live
## screenshots, 2026-10-30; docs/dialogue/111.md) but the success line, which follows Nexon's "friend00" (OpenMG v12
## Scripts/friend.s, translated) and is tagged TODO_DIALOG.
extends NpcScript

const PRICE: int = 100000
const SLOTS: int = 5
const OFFER: String = (
	"I hope I can make as much as yesterday... well, hello! Don't you want to extend your buddy list? You look like "
	+ "someone who'd have a whole lot of friends... well, what do you think? With some money, I can make it happen for "
	+ "you. Remember, though, it only applies to one character at a time, so it won't affect any of your other "
	+ "characters on your account. Do you want to do it?"
)
const OFFER_DECLINED: String = (
	"I see... You don't have as many friends as I thought you would. Hahaha, just kidding! Anyway, if you feel like "
	+ "changing your mind, please feel free to come back and we'll talk business. If you make a lot of friends, then "
	+ "you know... hehe..."
)
const PRICE_QUESTION: String = (
	"All right, good call! It's not that expensive actually. #b100,000 Mesos, and I'll add 5 more slots to your buddy "
	+ "list#k. And no, I won't be selling them individually. Once you buy it, it's going to be permanently on your "
	+ "buddy list. So if you're one of those that needs more space there, then you might as well do it. What do you "
	+ "think? Will you spend 100,000 Mesos for it?"
)
const PRICE_DECLINED: String = (
	"I see... I don't think you have as many friends as I thought you would. If not, maybe you just don't have "
	+ "100,000 Mesos with you right this minute? Anyway, if you ever change your mind, come back and we'll talk "
	+ "business. That is, of course, once you've had some financial relief... Hehe..."
)
## With the most slots the list can have.
const CANT_EXTEND: String = (
	"Hey... are you sure you have #b100,000 Mesos#k?? If so, then check and see if you have extended your buddy list "
	+ "to the max. Even if you pay up, the most you can have on your buddy list is #b%d#k."
)


func talk() -> void:
	var answer: int = await ask_yes_no(OFFER)
	if answer == NO:
		await say(OFFER_DECLINED, false, true)
		return
	if answer != YES:
		return
	answer = await ask_yes_no(PRICE_QUESTION)
	if answer == NO:
		await say(PRICE_DECLINED, false, true)
		return
	if answer != YES:
		return
	var buddies: ServerBuddies = server.world.buddies if server.world != null else null
	if buddies == null or get_mesos() < PRICE or not ServerBuddies.can_expand(session.character, SLOTS):
		await say(CANT_EXTEND % ServerBuddies.MAX_CAPACITY, false, true)
		return
	gain_mesos(-PRICE)
	buddies.expand(session, SLOTS)
	# Next as on his other closing pages (assumed; this page wasn't recorded).
	await say(
		todo(
			"All right! Your buddy list has 5 extra slots now. Check for yourself. And if you need more room "
			+ "on your buddy list, you know who to look for. Of course, it won't be free... Well, see you..."
		),
		false,
		true,
	)
