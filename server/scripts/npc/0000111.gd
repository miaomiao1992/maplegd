## Mr. Goldstein, the Buddy List Admin in Lith Harbor (CW script "goldstein_111"), following Nexon's "friend00"
## (OpenMG v12 Scripts/friend.s, translated): 250,000 mesos for 5 more buddy slots, up to
## [constant ServerBuddies.MAX_CAPACITY] (M: CW's price and cap are server-side). Lines tagged TODO_DIALOG.
extends NpcScript

const PRICE: int = 250000
const SLOTS: int = 5


func talk() -> void:
	var answer: int = await ask_yes_no(
		todo(
			"I hope I can do as much as yesterday... Well, hello! Don't you want to "
			+ "expand your buddy list? You look like someone with a lot of friends... Well, what do you think? With a "
			+ "little money, I can make it happen. Remember, though, that this only applies to one character at a "
			+ "time, so it won't affect any other character on your account. Are you in?"
		)
	)
	if answer == NO:
		await say(
			todo(
				"I see... You don't have as many friends as I thought. Hahaha, just kidding! Anyway, if you "
				+ "change your mind, feel free to come back and we'll do business. If you make a lot of friends, "
				+ "you'll know... hehe..."
			)
		)
		return
	if answer != YES:
		return
	answer = await ask_yes_no(
		todo(
			"All right, good call! It's really not that expensive. #b250,000 mesos and I'll "
			+ "add 5 more slots to your buddy list#k. And no, I won't sell them one at a time. Once you buy it, it "
			+ "stays on your buddy list for good. If you're one of those who need more room, you should do it. What "
			+ "do you think? Will you spend 250,000 mesos on it?"
		)
	)
	if answer == NO:
		await say(
			todo(
				"I see... I don't think you have as many friends as I thought. Or maybe you just don't have "
				+ "250,000 mesos on you right now? Anyway, if you change your mind, come back and we'll do business. "
				+ "That is, of course, once you've got some financial relief... hehe..."
			)
		)
		return
	if answer != YES:
		return
	var buddies: ServerBuddies = server.world.buddies if server.world != null else null
	if buddies == null or get_mesos() < PRICE or not ServerBuddies.can_expand(session.character, SLOTS):
		await say(
			todo(
				"Hey... are you sure you have #b250,000 mesos#k? If you do, check whether your buddy list is "
				+ "already at its maximum. Even paying, the most you can have on your buddy list is #b%d#k."
				% ServerBuddies.MAX_CAPACITY
			)
		)
		return
	gain_mesos(-PRICE)
	buddies.expand(session, SLOTS)
	await say(
		todo(
			"All right! Your buddy list has 5 extra slots now. Check for yourself. And if you need more room "
			+ "on your buddy list, you know who to look for. Of course, it won't be free... Well, see you..."
		)
	)
