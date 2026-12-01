## Parties' messages (social.md "Party"): the request actions, the result lines, the invite answers, a party
## skill's mask bits and their builders.
## The ops stay in [Packet], the op registry.
class_name PartyPackets
extends PacketBuilder

## The slot bits of a party skill's mask (skills.md 19).
const SLOT_BITS: int = 6
## A party skill's mask without a party (skills.md 19).
const NO_PARTY_MASK: int = 0x80
## A request's "action".
const CREATE: int = 0
const INVITE_PLAYER: int = 1
const LEAVE: int = 2
const EXPEL: int = 3
const CHANGE_LEADER: int = 4
const SET_LOOT: int = 5
## A result line's "result".
const RESULT_CREATED: int = 0
const RESULT_ALREADY_IN: int = 1
const RESULT_NOT_IN: int = 2
const RESULT_NOT_LEADER: int = 3
const RESULT_FULL: int = 4
const RESULT_NOT_FOUND: int = 5
const RESULT_INVITEE_IN_PARTY: int = 6
const RESULT_INVITED_SELF: int = 7
const RESULT_INVITE_SENT: int = 8
const RESULT_DECLINED: int = 9
const RESULT_BUSY: int = 10
const RESULT_BLOCKED: int = 11
const RESULT_JOINED: int = 12
const RESULT_LEFT: int = 13
const RESULT_EXPELLED: int = 14
const RESULT_DISBANDED: int = 15
const RESULT_LEADER_CHANGED: int = 16
const RESULT_LOOT_CHANGED: int = 17
const RESULT_CANNOT_CHANGE_LEADER: int = 18
const RESULT_ALREADY_INVITED: int = 19
## A Pick-Up Rights change refused while party members are in combat (social.md "Party" 8).
const RESULT_LOOT_IN_COMBAT: int = 20
## The invitee's answer to an invite ([constant Packet.PARTY_REPLY]'s "answer").
const INVITE_DECLINED: int = 0
const INVITE_ACCEPTED: int = 1
## The invitee's client refused on its own: a dialog was open or the same invite is pending.
const INVITE_BUSY: int = 2
## The invitee's client refused on its own: its "accept party invites" option is off (or the inviter is
## blacklisted).
const INVITE_BLOCKED: int = 3


static func party_request(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.PARTY_REQUEST, action, extra)


static func party_reply(inviter_id: int, answer: int) -> Dictionary:
	return { "op": Packet.PARTY_REPLY, "inviter_id": inviter_id, "answer": answer }


## [param party]: [method ServerParty.describe]'s, or empty when the character has no party.
static func party_data(party: Dictionary) -> Dictionary:
	return { "op": Packet.PARTY_DATA, "party": party }


## [param loot_mode]: the party's Pick-Up Rights mode, read from the joined and loot-changed results.
static func party_result(
	result: int,
	name: String = "",
	character_id: int = 0,
	flag: bool = false,
	loot_mode: int = Parties.LOOT_CONTRIBUTION,
) -> Dictionary:
	return {
		"op": Packet.PARTY_RESULT,
		"result": result,
		"name": name,
		"character_id": character_id,
		"flag": flag,
		"loot_mode": loot_mode,
	}


static func party_invite(inviter_id: int, inviter_name: String, level: int, job: int) -> Dictionary:
	return { "op": Packet.PARTY_INVITE, "inviter_id": inviter_id, "name": inviter_name, "level": level, "job": job }


static func party_hp(character_id: int, hp: int, max_hp: int) -> Dictionary:
	return { "op": Packet.PARTY_HP, "character_id": character_id, "hp": hp, "max_hp": max_hp }
