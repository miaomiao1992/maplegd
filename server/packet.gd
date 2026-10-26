## The messages the client and the server exchange. Each is a [Dictionary] with an "op" and named fields, shaped
## like Classic World's packet of the same opcode (decomp/notes/mob-lifecycle-cw.md and the passes it lists): the
## fields keep CW's meaning, not its byte layout, since the server runs in-process for now and networking will
## be a transport change. Ops CW doesn't have, or whose CW opcode isn't identified, use clone ids from
## [constant CLONE_OP_BASE] up.
class_name Packet
extends RefCounted

## Ops without a known CW opcode start here.
const CLONE_OP_BASE: int = 100000

# Server → client (CW recv opcodes).
## CWvsContext::OnStatChanged: changed character stats ([method stat_changed]).
const STAT_CHANGED: int = 126
## CWvsContext::OnMessage: "type" 0 is a pickup result, 3 an EXP gain.
const MESSAGE: int = 139
## CMobPool::OnMobEnterField.
const MOB_ENTER_FIELD: int = 966
## CMobPool::OnMobLeaveField.
const MOB_LEAVE_FIELD: int = 977
## CMobPool::OnMobChangeController.
const MOB_CHANGE_CONTROLLER: int = 978
## CMob::OnCtrlAck: the answer to a controller's move.
const MOB_CTRL_ACK: int = 996
## CMob::OnHPIndicator.
const MOB_HP_INDICATOR: int = 1008
## CUser::OnChat (UserChat): a user's map chat line, with its log / balloon flags.
const USER_CHAT: int = 556
## CDropPool::OnDropEnterField / OnDropLeaveField.
const DROP_ENTER_FIELD: int = 1134
const DROP_LEAVE_FIELD: int = 1135
## The inventory changed (v83 0x1D InventoryOperation; CW's opcode isn't identified).
const INVENTORY_OPERATION: int = CLONE_OP_BASE + 1
## A mob's move relayed to the clients that don't control it (its path and action).
const MOB_MOVED: int = CLONE_OP_BASE + 4
## The character died: open the revive dialog (decomp/spec/field.md "Death and revive" 1; CW's opcode isn't
## identified), and whether reviving on the spot is offered.
const DEATH_DIALOG: int = CLONE_OP_BASE + 11
## The character lost (or gained) EXP outside a kill (recv 918: the change; decomp death.md 5).
const EXP_CHANGED: int = CLONE_OP_BASE + 13
## A user effect on the character: a Safety Charm saved its EXP (UserEffect type 12 with the item id).
const SAFETY_CHARM_USED: int = CLONE_OP_BASE + 14
## The server moves the character to another map (stands in for SetField; the client loads it and enters it).
const SET_FIELD: int = CLONE_OP_BASE + 12
## An item cooldown started or ended (decomp/spec/items.md "Client and server": remove flag, item id; CW's opcode
## isn't identified).
const ITEM_COOLDOWN: int = CLONE_OP_BASE + 8

# Client → server (CW send opcodes).
## A controlled mob's move (CMob::SendMoveRequest).
const MOB_MOVE: int = 763
## Melee, shoot and magic attacks, with each mob's damage lines.
const MELEE_ATTACK: int = 223
const SHOOT_ATTACK: int = 224
const MAGIC_ATTACK: int = 225
## Map chat (CField::SendChatMsg).
const CHAT: int = 231
## CW's transfer request (op 209; decomp/spec/field.md "Portals and map transfer" 3-4, "Death and revive" 2):
## a portal transfer names the portal (target -1); revive in town sends target 0 and no portal. The clone adds
## the character's position.
const TRANSFER_FIELD: int = 209
## The transfer request's target for a portal transfer, and for reviving in town.
const TRANSFER_BY_PORTAL: int = -1
const TRANSFER_REVIVE: int = 0
## The HP and MP regeneration requests (decomp/spec/characters.md "Regeneration": the action and position; empty).
const HP_REGEN: int = 749
const MP_REGEN: int = 750
## The character took damage (CP_UserHit).
const USER_HIT: int = 229
## UserHit's result (decomp/spec/combat.md): a hit, an avoided attack, a guarded one.
const HIT_RESULT_HIT: int = 1
const HIT_RESULT_MISS: int = 2
const HIT_RESULT_GUARD: int = 3
## Pick up a drop (CW's request is virtualized; v83 CP 202).
const DROP_PICKUP: int = CLONE_OP_BASE + 2
## The client entered a map (stands in for the login and field-transfer flow).
const ENTER_FIELD: int = CLONE_OP_BASE + 3
## Move an item between slots of a tab, or drop it on the field (destination 0) (decomp/spec/items.md "Client and
## server"; CW's opcode isn't identified). The clone adds the character's position for the drop.
const ITEM_MOVE: int = CLONE_OP_BASE + 5
## Drop mesos (decomp/spec/items.md 10; CW's opcode isn't identified), with the character's position.
const MESO_DROP: int = CLONE_OP_BASE + 6
## Use an item from the Use tab (decomp/spec/items.md "Using items": the slot and the item id).
const USE_ITEM: int = CLONE_OP_BASE + 7
## Gather or sort one inventory tab (decomp/spec/items.md 11: the tab).
const GATHER_ITEMS: int = CLONE_OP_BASE + 9
const SORT_ITEMS: int = CLONE_OP_BASE + 10
## Spend AP on one stat (decomp/spec/ui-windows.md 15: the stat flag and an amount, 1 for the + button; CW's
## opcode isn't identified). The clone names the stat by its [CharacterStats] property.
const ABILITY_UP: int = CLONE_OP_BASE + 15
## Spend SP on a skill (decomp/spec/characters.md "SP spending" 5: the skill id and a count; CW's opcode isn't
## identified).
const SKILL_UP: int = CLONE_OP_BASE + 16
## Skill levels changed (ChangeSkillRecordResult: skill id → level), with the exclusive flag.
const SKILL_CHANGED: int = CLONE_OP_BASE + 17
## The character's key settings (decomp/spec/ui-windows.md "Client and server": sent at login): the three presets,
## the active one and the quick-slot keys.
const KEY_MAP: int = CLONE_OP_BASE + 18
## Change a preset's key bindings (send 409 mode 0: only the changed keys, scan code → [type, id]).
const CHANGE_KEY_MAP: int = CLONE_OP_BASE + 19
## Make a preset the active one (send 409 mode 3); the server answers with [constant KEY_PRESET].
const SELECT_KEY_PRESET: int = CLONE_OP_BASE + 20
## The active preset changed (CW: the QuestEx 100972 record).
const KEY_PRESET: int = CLONE_OP_BASE + 21
## Set the quick slot's 32 keys (send 549).
const CHANGE_QUICK_SLOT_KEYS: int = CLONE_OP_BASE + 22
## Back to character select: a non-empty re-login "token" (an empty one does nothing), the "world" and "channel".
const GO_TO_SELECT: int = CLONE_OP_BASE + 170
## Use Portable Storage from Cash "slot".
const PORTABLE_STORAGE: int = CLONE_OP_BASE + 168
## Turn an effect item on ("item_id") or off (0), from Cash "slot" (0 from an item key).
const EFFECT_ITEM_USE: int = CLONE_OP_BASE + 166
## Character "character_id" shows effect item "item_id" (0 for none).
const EFFECT_ITEM: int = CLONE_OP_BASE + 167
## Use a script item ("tab", "slot", "item_id"; items.md "Special consumables" 5).
const SCRIPT_ITEM: int = CLONE_OP_BASE + 163
## A notice dialog with "text".
const NOTICE: int = CLONE_OP_BASE + 164
## A chat line: "text" of log "type".
const CHAT_LINE: int = CLONE_OP_BASE + 165
## The character's tabs with more than 30 slots ("counts": tab → slots).
const INVENTORY_SLOTS: int = CLONE_OP_BASE + 162
## Use an AP or SP Reset Scroll ("slot", "item_id"; items.md "Special consumables" 3).
const STAT_RESET: int = CLONE_OP_BASE + 160
## A reset scroll's result: "item_id", "success" (the notice SP 3585-3588).
const STAT_RESET_RESULT: int = CLONE_OP_BASE + 161
## Use a weather item ("slot", "item_id", the attached "text"; decomp/spec/field.md "Weather" 1).
const WEATHER_USE: int = CLONE_OP_BASE + 158
## The map's weather starts ("item_id", "name" and "text" of the user, the notice's "seconds") or ends (item 0).
const WEATHER: int = CLONE_OP_BASE + 159
## Take an auto screenshot after "delay_ms" (≤ 0: now) when the Options window's Auto Screenshot is on
## (ui-windows.md 73b).
const AUTO_SCREENSHOT: int = CLONE_OP_BASE + 157
## The pet's HP (kind 0) or MP (kind 1) potion was set ("item_id", 0 clears it), kept with the key settings.
const SET_PET_POTION: int = CLONE_OP_BASE + 156
## Use a buff or toggle skill (decomp/spec/skills.md "Client and server": the skill id and level, the position;
## the party mask comes with party buffs).
const SKILL_USE: int = CLONE_OP_BASE + 23
## Cancel a buff (a toggle's second use, Dark Sight broken by the attack key, a right-clicked buff icon): the skill
## id.
const SKILL_CANCEL: int = CLONE_OP_BASE + 24
## The client's empty "a buff has expired" request (decomp/spec/buffs.md 12).
const BUFF_EXPIRED: int = CLONE_OP_BASE + 25
## Server → client: temporary stats set ([method temporary_stat_set]) and reset ([method temporary_stat_reset])
## (buffs.md "Packets").
const TEMPORARY_STAT_SET: int = CLONE_OP_BASE + 26
const TEMPORARY_STAT_RESET: int = CLONE_OP_BASE + 27
## A skill's server cooldown started (its length) or ended (0) (skills.md 11).
const SKILL_COOLDOWN: int = CLONE_OP_BASE + 28
## A user effect on the character: [constant USER_EFFECT_HEAL] shows a heal number (decomp/spec/buffs.md "Using a
## buff": type 16 with the amount; CW's opcodes are 728 for the user, 694 for others).
const USER_EFFECT: int = CLONE_OP_BASE + 29
const USER_EFFECT_HEAL: int = 16
## The items a quest gave and took (CW user effect 8): "entries" = [item id, count] each.
const USER_EFFECT_QUEST_ITEMS: int = 8
## The quest-clear user effect (CW type 15, no payload; quests.md 1c): Game/QuestClear and BasicEff's QuestClear art
## (none live).
const USER_EFFECT_QUEST_CLEAR: int = 15
## A party buff or Heal reached the character ("skill_id"): the skill's "affected" once (buffs.md; CW type 4).
const USER_EFFECT_AFFECTED: int = 4
## Citizenship (characters.md "Citizenship" 4): a contribution gain or joining (83; "town", "amount", the chat line
## when the amount isn't 0) and a promotion (84; "town").
const USER_EFFECT_CITIZENSHIP_GET: int = 83
const USER_EFFECT_CITIZENSHIP_GRADE_UP: int = 84
## A mob's temporary stats set / reset (buffs.md "Packets": CMob::OnStatSet / OnStatReset; the clone's own ids).
const MOB_STAT_SET: int = CLONE_OP_BASE + 30
const MOB_STAT_RESET: int = CLONE_OP_BASE + 31
## Talk to an NPC (decomp/spec/npcs.md "Client and server": the clone names the NPC by template id), the character's
## position.
const NPC_TALK: int = CLONE_OP_BASE + 32
## Server → client: a script dialog (npcs.md "Script dialogs": the NPC, the type, the text and the type's fields).
const NPC_DIALOG: int = CLONE_OP_BASE + 33
## A dialog reply: its type and the answer (null when the dialog was closed).
const NPC_DIALOG_REPLY: int = CLONE_OP_BASE + 34
## A script portal request (field.md "Portals and map transfer" 3: the portal name and the character's position;
## CW's opcode isn't identified).
const SCRIPT_PORTAL: int = CLONE_OP_BASE + 35
## Server → client: a transfer request was refused (field.md "Portals and map transfer" 10: the reason, and the
## text for reasons 3 and 5); the client unlocks.
const TRANSFER_IGNORED: int = CLONE_OP_BASE + 36
## TRANSFER_IGNORED reasons.
const TRANSFER_CLOSED: int = 1
const TRANSFER_CANNOT_GO: int = 2
const TRANSFER_TEXT: int = 3
const TRANSFER_CANNOT_TELEPORT: int = 4
const TRANSFER_TEXT_2: int = 5
## Server → client: an NPC shop opens (decomp/spec/npcs.md "Shops" 1-2: the NPC and its goods; CW's opcode isn't
## identified).
const SHOP_OPEN: int = CLONE_OP_BASE + 37
## A shop request (npcs.md "Client and server": buy, sell, recharge or close, by "type").
const SHOP_REQUEST: int = CLONE_OP_BASE + 38
## Server → client: a shop request's result (npcs.md "Shops" 8, CW numbering).
const SHOP_RESULT: int = CLONE_OP_BASE + 39
## SHOP_REQUEST types.
const SHOP_BUY: int = 0
const SHOP_SELL: int = 1
const SHOP_RECHARGE: int = 2
const SHOP_CLOSE: int = 3
## Buys back a stack sold to this shop (its index in the shop's buy-back list).
const SHOP_BUY_BACK: int = 4
## SHOP_RESULT codes the clone's server sends (CW numbering).
const SHOP_OK: int = 0
const SHOP_NO_STOCK: int = 1
const SHOP_NO_MESOS: int = 2
const SHOP_INVENTORY_FULL: int = 9
const SHOP_TOO_MANY_MESOS: int = 13
const SHOP_UNDER_LEVEL: int = 21
const SHOP_OVER_LEVEL: int = 22
const SHOP_UNKNOWN_ERROR: int = 28
## Server → client: storage opens, or a storage request's result with its contents (npcs.md "Storage" 2, 10).
const STORAGE_RESULT: int = CLONE_OP_BASE + 40
## A storage request (npcs.md "Client and server": get, put, sort, mesos or close, by "type").
const STORAGE_REQUEST: int = CLONE_OP_BASE + 41
## STORAGE_REQUEST types.
const STORAGE_GET: int = 0
const STORAGE_PUT: int = 1
const STORAGE_SORT: int = 2
const STORAGE_MESOS: int = 3
const STORAGE_CLOSE: int = 4
## STORAGE_RESULT codes (CW numbering, npcs.md "Storage" 10).
const STORAGE_GOT: int = 9
const STORAGE_INVENTORY_FULL: int = 10
const STORAGE_NO_MESOS: int = 11
const STORAGE_ONE_OF_A_KIND: int = 12
const STORAGE_PUT_DONE: int = 13
const STORAGE_SORTED: int = 15
const STORAGE_NO_FEE: int = 16
const STORAGE_FULL: int = 17
const STORAGE_MESOS_DONE: int = 19
const STORAGE_MESO_LIMIT: int = 21
const STORAGE_CANT_STORE_MESOS: int = 22
const STORAGE_OPENED: int = 24
const STORAGE_UNKNOWN_ERROR: int = 14
## A quest request (decomp/spec/quests.md "Actions": the action, the quest, the NPC, the reward selection; CW send 337).
const QUEST_ACTION: int = CLONE_OP_BASE + 42
## Server → client: one quest record changed (quests.md "Records" 5: quest, state, progress or completion time).
const QUEST_RECORD: int = CLONE_OP_BASE + 43
## Server → client: a quest request's result (quests.md "Results"; CW recv 733).
const QUEST_RESULT: int = CLONE_OP_BASE + 44
## Server → client: every quest record, with the first stage (the character data's quest sections).
const QUEST_RECORDS: int = CLONE_OP_BASE + 45
## The field clock (decomp/spec/field.md "Clocks"): type 2 a timer (seconds), type 1 the time of day for the map
## clock; CLOCK_DESTROY removes the timer.
const CLOCK: int = CLONE_OP_BASE + 46
const CLOCK_DESTROY: int = CLONE_OP_BASE + 47
const CLOCK_TIME_OF_DAY: int = 1
const CLOCK_TIMER: int = 2
## Reactors (decomp/spec/field.md "Reactors"): enter, change state and leave (server → client), and the hit request.
const REACTOR_ENTER: int = CLONE_OP_BASE + 48
const REACTOR_CHANGE: int = CLONE_OP_BASE + 49
const REACTOR_LEAVE: int = CLONE_OP_BASE + 50
const REACTOR_HIT: int = CLONE_OP_BASE + 51
## Sitting (decomp/spec/field.md "Seats and chairs"): the request (a seat, a chair, or neither to stand up) and the
## server's answer.
const SIT: int = CLONE_OP_BASE + 52
const SIT_RESULT: int = CLONE_OP_BASE + 53
## The ship (field.md "Ships and instanced maps" 3): the client's state request on entry, the state answer
## (0 / 1 / 6 arrive, 2 / 5 leave) and the move broadcast ((12, 6) arrive, (8, 2) leave).
const SHIP_REQUEST: int = CLONE_OP_BASE + 54
const SHIP_STATE: int = CLONE_OP_BASE + 55
const SHIP_MOVE: int = CLONE_OP_BASE + 56
## (CLONE_OP_BASE + 57 was the old position report, replaced by USER_MOVE.)
## A field effect for the whole map (decomp/spec/field.md "Field effects and KPQ" 1): "subtype" plus its fields.
const FIELD_EFFECT: int = CLONE_OP_BASE + 58
## The client's in-map teleport report (field.md "In-map teleport report"): the source and target portal names and
## positions, and the collision flag. The client already moved; the server checks and takes the position.
const TELEPORT_REPORT: int = CLONE_OP_BASE + 59
## The server's damage on a mob ("id", "damage"; negative heals) and a mob skill's once-art on a mob ("id", "reason").
const MOB_DAMAGED: int = CLONE_OP_BASE + 60
const MOB_AFFECTED: int = CLONE_OP_BASE + 61
## A scroll used on an equip ("scroll_slot", "tab", "position"; items.md "Scrolling" 1) and its result to the map
## ("character_id", "result" (ServerScrolls.Result), "scroll_id", "equip_id").
const SCROLL: int = CLONE_OP_BASE + 62
const SCROLL_RESULT: int = CLONE_OP_BASE + 63
## A debug scene's extra mob ("template_id", "x", "y", "foothold_id"); debug builds only.
const DEBUG_SPAWN_MOB: int = CLONE_OP_BASE + 64
## A network client's first message ("stats": CharacterStats.to_data(), "equipment", "items"; a stand-in for logging in)
## and the server's answer ("character_id").
const JOIN: int = CLONE_OP_BASE + 65
const JOINED: int = CLONE_OP_BASE + 66
## The whole character on the first stage ("stats": CharacterStats.to_data()); the client takes it over its own.
const CHARACTER_DATA: int = CLONE_OP_BASE + 67
## The login flow (login-and-channels.md, characters.md; the clone's own messages in CW's order): login, the world
## list, a channel's character list, name checks, creation, the two-step deletion, selection and logout.
const LOGIN: int = CLONE_OP_BASE + 68
const LOGIN_RESULT: int = CLONE_OP_BASE + 69
const WORLD_LIST_REQUEST: int = CLONE_OP_BASE + 70
const WORLD_LIST: int = CLONE_OP_BASE + 71
const CHANNEL_SELECT: int = CLONE_OP_BASE + 72
const CHARACTER_LIST: int = CLONE_OP_BASE + 73
const NAME_CHECK: int = CLONE_OP_BASE + 74
const NAME_CHECK_RESULT: int = CLONE_OP_BASE + 75
const CREATE_CHARACTER: int = CLONE_OP_BASE + 76
const CREATE_RESULT: int = CLONE_OP_BASE + 77
const DELETE_RESERVE: int = CLONE_OP_BASE + 78
const DELETE_CANCEL: int = CLONE_OP_BASE + 79
const DELETE_CHARACTER: int = CLONE_OP_BASE + 80
const DELETE_RESULT: int = CLONE_OP_BASE + 81
const SELECT_CHARACTER: int = CLONE_OP_BASE + 82
const SELECT_RESULT: int = CLONE_OP_BASE + 83
const LOGOUT: int = CLONE_OP_BASE + 84
## Picking a world on the server select (it opens the world's channel list with its status).
const WORLD_SELECT: int = CLONE_OP_BASE + 86
const CHANNEL_STATUS: int = CLONE_OP_BASE + 87
## A channel change (login-and-channels.md "Channel change"): the request (the target channel, 0-based), the
## server's refusal (a reason) and its go-ahead (the channel, and the map and spawn portal to enter again).
const CHANGE_CHANNEL: int = CLONE_OP_BASE + 88
## Other players (Phase 5 step 6; field.md "Other players entering and leaving", movement.md "Client and server"):
## a character entering the map (sent to the others, and the others to it), leaving, the local character's movement
## path and its relay to the others, and a changed look (equipment).
const USER_ENTER: int = CLONE_OP_BASE + 91
const USER_LEAVE: int = CLONE_OP_BASE + 92
const USER_MOVE: int = CLONE_OP_BASE + 93
const USER_MOVED: int = CLONE_OP_BASE + 94
const USER_LOOK: int = CLONE_OP_BASE + 95
## A user effect on another player (remote-players.md 4-5): [constant REMOTE_EFFECT_LEVEL_UP] (no payload) or
## [constant REMOTE_EFFECT_JOB_CHANGED] ("job").
const USER_EFFECT_REMOTE: int = CLONE_OP_BASE + 97
const REMOTE_EFFECT_LEVEL_UP: int = 0
const REMOTE_EFFECT_JOB_CHANGED: int = 14
## A skill used ("skill_id", "skill_level"): its use effect, pose and Use sound by distance.
const REMOTE_EFFECT_SKILL_USE: int = 1
## A party buff or Heal reached that player ("skill_id").
const REMOTE_EFFECT_AFFECTED: int = 4
## Another player sat on a map seat or a chair, or stood up (seat −1, chair 0).
const USER_CHAIR: int = CLONE_OP_BASE + 96
## An emote (remote-players.md 15): the local character's request ("expression", "duration_ms"; −1 = one pass) and
## its relay to the others ("character_id" added).
const EMOTION: int = CLONE_OP_BASE + 98
const USER_EMOTION: int = CLONE_OP_BASE + 99
## Another player's temporary stats others can see, set ("stats": stat → [n, reason]) or reset ("stats": the stats)
## (remote-players.md 16; buffs.md "Remote set"). Boosters, Magic Guard, Invincible, Bless and indie stats have no
## remote bit.
const USER_TEMPORARY_SET: int = CLONE_OP_BASE + 100
const USER_TEMPORARY_RESET: int = CLONE_OP_BASE + 101
const REMOTE_TEMPORARY_STATS: Array[int] = [
	TemporaryStats.FINAL_ATTACK,
	TemporaryStats.SPEED,
	TemporaryStats.STUN,
	TemporaryStats.DARKNESS,
	TemporaryStats.SEAL,
	TemporaryStats.WEAKNESS,
	TemporaryStats.CURSE,
	TemporaryStats.SLOW,
	TemporaryStats.POISON,
	TemporaryStats.DARK_SIGHT,
	TemporaryStats.SOUL_ARROW,
	TemporaryStats.MORPH,
]
## The highest expression a remote emote may set (avatar.md 23: 39 slots).
const MAX_EXPRESSION: int = 38
## Another player's attack (remote-players.md 20): its melee / shoot / magic message as "type", with
## "character_id".
const USER_ATTACK: int = CLONE_OP_BASE + 102
## Another player hurt (remote-players.md 21): "damage", "result", "mob_id", "attack" (−1 touch).
const USER_HURT: int = CLONE_OP_BASE + 103
## Parties (social.md "Party"; the clone's own messages): the client's request ("action" PARTY_* with "name" for an
## invite, "character_id" for expel / change leader, "leader_loot" for Pick-Up Rights) and its answer to an invite
## ("inviter_id", "answer" INVITE_*); the server's party data (the party, or empty for none), a result line
## ("result" RESULT_*, "name", "character_id", "flag"), an invite to answer ("inviter_id", "name", "level", "job")
## and a party member's HP for the overhead bar ("character_id", "hp", "max_hp").
const PARTY_REQUEST: int = CLONE_OP_BASE + 104
const PARTY_REPLY: int = CLONE_OP_BASE + 105
const PARTY_DATA: int = CLONE_OP_BASE + 106
const PARTY_RESULT: int = CLONE_OP_BASE + 107
const PARTY_INVITE: int = CLONE_OP_BASE + 108
const PARTY_HP: int = CLONE_OP_BASE + 109
## A party skill's mask without a party, and the slot bits (skills.md 19).
const NO_PARTY_MASK: int = 0x80
const PARTY_SLOT_BITS: int = 6
## Group chat (social.md "Group chat"): the sender's line ("kind", "recipients" character ids, "text") and its delivery
## to each recipient ("kind", "character_id", "name", "text"); the sender logs its own line, so it isn't echoed.
const GROUP_CHAT: int = CLONE_OP_BASE + 110
const GROUP_CHAT_LINE: int = CLONE_OP_BASE + 111
const GROUP_BUDDY: int = 0
const GROUP_PARTY: int = 1
## Whispers and find (social.md "Whispers and find"): the request ("target", "text"), its result ("target", "found"),
## an arriving whisper ("name", "channel", "channel_name", "same_channel", "text"), a find request ("target") and its
## answer ("target", "kind" FIND_*, "map_id", "channel").
const WHISPER: int = CLONE_OP_BASE + 112
const WHISPER_RESULT: int = CLONE_OP_BASE + 113
const WHISPER_IN: int = CLONE_OP_BASE + 114
## The receiver's client dropped a whisper (its Whispers option is off, ui-windows.md 73b): "name" the sender, who is
## told the receiver has whispers disabled.
const WHISPER_BLOCK: int = CLONE_OP_BASE + 155
const FIND: int = CLONE_OP_BASE + 115
const FIND_RESULT: int = CLONE_OP_BASE + 116
const FIND_NOT_FOUND: int = 0
const FIND_MAP: int = 1
const FIND_OTHER_CHANNEL: int = 2
const FIND_CASH_SHOP: int = 3
## Megaphones (social.md "Megaphones and notices"): the use ("slot", "item_id", "text", "whisper") and the line
## everyone gets ("kind" 0 megaphone / 1 super, "text" as "Name : text", "channel", "whisper").
const MEGAPHONE: int = CLONE_OP_BASE + 117
const MEGAPHONE_LINE: int = CLONE_OP_BASE + 118
## A megaphone request went out (its dialog closes only then; social.md "Megaphones and notices", Keys).
const MEGAPHONE_SENT: int = CLONE_OP_BASE + 171
## Reports (social.md "Report"; [ServerReports]): the request ("reason" code, "name", "details", "records"
## [{"sender", "text", "kind"}], none for codes 9 / 13), the result ("code" REPORT_*, "limit" and "used" on a success)
## and the state the server pushes on field entry ("limit", "used", "open").
const REPORT: int = CLONE_OP_BASE + 172
const REPORT_RESULT: int = CLONE_OP_BASE + 173
const REPORT_STATE: int = CLONE_OP_BASE + 174
const REPORT_SUCCESS: int = 2
const REPORT_TRY_LATER: int = 65
const REPORT_CHECK_NAME: int = 66
const REPORT_NO_CONNECTION: int = 67
const REPORT_LIMIT: int = 68
const REPORT_HOURS: int = 69
const REPORT_OTHER_CHANNEL: int = 70
const REPORT_FALSE_CITED: int = 71
const REPORT_SELF: int = 72
## The admin dev tools ([ServerDevTools]; clone-only): a request ("action" DEV_*, its fields) and the state the server
## sends ("admin", "settings" [DevSettings]).
const DEV: int = CLONE_OP_BASE + 175
const DEV_STATE: int = CLONE_OP_BASE + 176
## An admin's player pickup holds or throws this client's character ("x", "y", "vx", "vy", "held").
const DEV_HOLD: int = CLONE_OP_BASE + 177
## A slash command the client doesn't run itself ("line"; [ServerCommands]).
const COMMAND: int = CLONE_OP_BASE + 178
## The scrolling notice at the top of the screen ("text"; empty clears it; social.md "Server notices" 4a).
const NOTICE_TICKER: int = CLONE_OP_BASE + 179
## The server shuts down: the client quits.
const SHUTDOWN: int = CLONE_OP_BASE + 180
const DEV_SETTINGS: String = "settings"
## "map_id"
const DEV_WARP: String = "warp"
## "npc_id"
const DEV_TALK: String = "talk"
## "mob_id", "count"
const DEV_SPAWN: String = "spawn"
## "item_id", "count", "best", "drop"
const DEV_ITEM: String = "item"
## "character_id", "x", "y", "vx", "vy", "held"
const DEV_DRAG: String = "drag"
## "on": the admin takes control of every mob on the map (the client holds them at the cursor)
const DEV_VACUUM: String = "vacuum"
## "x", "y": the vacuum's cursor (every mob on the map snaps there)
const DEV_VACUUM_AT: String = "vacuum_at"
## "values": base stats by CharacterStats name ("sp": the current job's book)
const DEV_STATS: String = "stats"
## "skin", "face", "hair"
const DEV_LOOK: String = "look"
## "skill_id", "level"
const DEV_BUFF: String = "buff"
## "quest_id", "state" (QuestRecords.State), "value"
const DEV_QUEST: String = "quest"
## "slots": inventory tab → slot count, "storage": the storage's slot count
const DEV_SLOTS: String = "slots"
## "name", "level", "closeness", "fullness" of the summoned pet
const DEV_PET: String = "pet"
## Buddies and the blacklist (social.md "Buddy list"; [ServerBuddies]): the request ("action" BUDDY_* and its
## fields), the list ("capacity", "groups", "entries" [{"id", "name", "group", "memo", "requested", "job", "level",
## "channel"}], "invisible", "blacklist" [{"name", "memo"}]), a result line ("result", "name"), an incoming request
## ("character_id", "name"), a buddy's login notice ("name") and a buddy's location ("character_id", "kind" FIND_*,
## "map_id", "channel_name").
const BUDDY_REQUEST: int = CLONE_OP_BASE + 119
const BUDDY_LIST: int = CLONE_OP_BASE + 120
const BUDDY_RESULT: int = CLONE_OP_BASE + 121
const BUDDY_INVITE: int = CLONE_OP_BASE + 122
const BUDDY_LOGIN: int = CLONE_OP_BASE + 123
const BUDDY_LOCATION: int = CLONE_OP_BASE + 124
const BUDDY_ADD: int = 0
const BUDDY_REPLY: int = 1
const BUDDY_DELETE: int = 2
const BUDDY_MEMO: int = 3
const BUDDY_MOVE: int = 4
const BUDDY_RENAME_GROUP: int = 5
const BUDDY_DELETE_GROUP: int = 6
const BUDDY_ORDER: int = 7
const BUDDY_INVISIBLE: int = 8
const BUDDY_FIND: int = 9
const BLACKLIST_ADD: int = 10
const BLACKLIST_DELETE: int = 11
const BLACKLIST_MEMO: int = 12
## Character info and fame (characters.md "Fame"): the info request ("character_id") and its answer ("character_id",
## "name", "level", "job", "fame", "look"); a fame request ("character_id", "up") and its result ("result" FAME_*,
## "name", "up", "fame", "character_id").
const CHARACTER_INFO_REQUEST: int = CLONE_OP_BASE + 125
const CHARACTER_INFO: int = CLONE_OP_BASE + 126
const FAME: int = CLONE_OP_BASE + 127
const FAME_RESULT: int = CLONE_OP_BASE + 128
## MapleChat (social.md "MapleChat" 5-5a): a request ("action" MAPLE_CHAT_CREATE / LEAVE / CHAT / INVITE / ACCEPT /
## DECLINE with "name", "text" or "room_id") and an event for a room ("room_id", "action" MAPLE_CHAT_EVENT_*).
const MAPLE_CHAT: int = CLONE_OP_BASE + 129
const MAPLE_CHAT_EVENT: int = CLONE_OP_BASE + 130
const MAPLE_CHAT_CREATE: int = 0
const MAPLE_CHAT_LEAVE: int = 1
const MAPLE_CHAT_CHAT: int = 3
const MAPLE_CHAT_INVITE: int = 5
const MAPLE_CHAT_ACCEPT: int = 7
const MAPLE_CHAT_DECLINE: int = 8
## Events: the open result ("result"), the room closed for you, a line ("name", "text"), the six member records
## ("members": {"slot", "character_id", "name", "look"}), an invite ("name"), the join result ("result") and a
## declined invite ("name").
const MAPLE_CHAT_EVENT_OPENED: int = 0
const MAPLE_CHAT_EVENT_CLOSED: int = 1
const MAPLE_CHAT_EVENT_LINE: int = 3
const MAPLE_CHAT_EVENT_MEMBERS: int = 4
const MAPLE_CHAT_EVENT_INVITE: int = 6
const MAPLE_CHAT_EVENT_JOIN_RESULT: int = 7
const MAPLE_CHAT_EVENT_DECLINED: int = 8
const MAPLE_CHAT_OK: int = 0
const MAPLE_CHAT_ALREADY_IN: int = 2
const MAPLE_CHAT_NOT_FOUND: int = 4
const MAPLE_CHAT_FULL: int = 5
const MAPLE_CHAT_NO_USER: int = 7
## Trade (social.md "Trade"): a request ("action" TRADE_INVITE "character_id", ACCEPT / DECLINE "trade_id", PUT_ITEM
## "tab" "slot" "item_id" "quantity" "cell", PUT_MESOS "amount", CHAT "text", CONFIRM, CANCEL) and an event ("action"
## TRADE_EVENT_*: OPENED "partner" ({} while waiting), INVITED "trade_id" "name", JOINED "partner", ITEM "own" "cell"
## "item", MESOS "own" "amount", CHAT "own" "name" "text", PARTNER_CONFIRMED, REFUSED "reason" "name", RESULT "result"
## with "offered" / "received" on success).
const TRADE: int = CLONE_OP_BASE + 131
const TRADE_EVENT: int = CLONE_OP_BASE + 132
const TRADE_INVITE: int = 0
const TRADE_ACCEPT: int = 1
const TRADE_DECLINE: int = 2
const TRADE_PUT_ITEM: int = 3
const TRADE_PUT_MESOS: int = 4
const TRADE_CHAT: int = 5
const TRADE_CONFIRM: int = 6
const TRADE_CANCEL: int = 7
const TRADE_EVENT_OPENED: int = 0
const TRADE_EVENT_INVITED: int = 1
const TRADE_EVENT_JOINED: int = 2
const TRADE_EVENT_ITEM: int = 3
const TRADE_EVENT_MESOS: int = 4
const TRADE_EVENT_CHAT: int = 5
const TRADE_EVENT_PARTNER_CONFIRMED: int = 6
const TRADE_EVENT_REFUSED: int = 7
const TRADE_EVENT_RESULT: int = 8
## Invite results for the inviter (chat lines, social.md "Trade" 2): not found, busy, declined, later.
const TRADE_REFUSED_NOT_FOUND: int = 1
const TRADE_REFUSED_BUSY: int = 2
const TRADE_REFUSED_DECLINED: int = 3
const TRADE_REFUSED_LATER: int = 5
## The invitee's Trade Requests option is off, or it blacklisted the inviter (SP 457).
const TRADE_REFUSED_NOT_ACCEPTING: int = 4
## Why a side's room closed (social.md "Trade" 10): left by itself (no notice), cancelled, cancelled by the other
## side, the other side on another map, unsuccessful, one-of-a-kind, the meso limit, success.
const TRADE_RESULT_LEFT: int = 2
const TRADE_RESULT_CANCELLED: int = 1
const TRADE_RESULT_PARTNER_CANCELLED: int = 3
const TRADE_RESULT_MOVED: int = 11
const TRADE_RESULT_FAILED: int = 13
const TRADE_RESULT_ONE_OF_A_KIND: int = 14
const TRADE_RESULT_MESO_CAP: int = 15
const TRADE_RESULT_SUCCESS: int = 9
## The Mailbox (ui-windows.md 77-79): a request ("mail_id", "action" MAIL_CLAIM / MAIL_DELETE), the list the server
## pushes ("mails", "append": a new mail added, else the whole list) and a claim's result ("result" MAIL_RESULT_*,
## "mail_id", and the mail).
const MAIL: int = CLONE_OP_BASE + 133
## A quest-ex record changed ("quest_id", "value"; the citizenship record 510000 among them).
const QUEST_EX: int = CLONE_OP_BASE + 141
## A notice line for everyone (the chat log's notice type; the Citizen of Honor announcement): "text".
const NOTICE_LINE: int = CLONE_OP_BASE + 142
## Crafting (ui-windows.md 84): a request ("action" ServerCrafting.START "profession" "key" "additive" "count" (-1 all),
## FINISH, CANCEL), its reply ("action", "code" ServerCrafting.SUCCESS…, and on success "key", "count" / "item_id",
## "item_count", "exp", "left") and a profession's level and EXP ("skill_id", "level", "exp", "leveled").
const CRAFT: int = CLONE_OP_BASE + 143
const CRAFT_RESULT: int = CLONE_OP_BASE + 144
const PROFESSION: int = CLONE_OP_BASE + 145
## The character's own new hair, face or skin ("appearance": {"skin", "face", "hair"}; the others get USER_LOOK).
const APPEARANCE: int = CLONE_OP_BASE + 146
## The Beauty Album ([ServerBeautyAlbum]): a request ("action" SAVE / APPLY / DELETE "tab" "slot", or FILM "slot" in
## the Cash tab) and the album ("action", "result", "tab", "album": tab → {"open", "slots": slot → look id}).
const BEAUTY_ALBUM: int = CLONE_OP_BASE + 147
const BEAUTY_ALBUM_STATE: int = CLONE_OP_BASE + 148
## Housing ([ServerHousing]): a request ("action" ServerHousing.VISIT … EXPAND with its fields) and an event
## ("action" ServerHousing.EVENT_RESULT … EVENT_FURNITURE_STATE with its fields).
const HOUSING: int = CLONE_OP_BASE + 149
const HOUSING_EVENT: int = CLONE_OP_BASE + 150
## Pets ([ServerPets]): a request ("action" ServerPets.Action with its fields) and an event ("action"
## ServerPets.Event with its fields; "character_id" names the owner).
const PET: int = CLONE_OP_BASE + 151
const PET_EVENT: int = CLONE_OP_BASE + 152
## The Cash Shop ([ServerCashShop]): a request ("action" ServerCashShop.Action with its fields) and an event ("action"
## ServerCashShop.Event with its fields).
const CASH_SHOP: int = CLONE_OP_BASE + 153
const CASH_SHOP_EVENT: int = CLONE_OP_BASE + 154
const MAIL_LIST: int = CLONE_OP_BASE + 134
const MAIL_RESULT: int = CLONE_OP_BASE + 135
const MAIL_CLAIM: int = 1
const MAIL_DELETE: int = 2
const MAIL_RESULT_FAILED: int = 0
const MAIL_RESULT_ITEM: int = 12
const MAIL_RESULT_MESOS: int = 14
const MAIL_RESULT_EXP: int = 15
const MAIL_RESULT_NO_ITEM: int = 23
## Mini rooms (social.md "Mini games"): a request ("action" MINI_ROOM_*: CREATE "kind" "title" "private" "password"
## "item_id" "board", ENTER "room_id" "password", LEAVE, CHAT "text", READY, START, MOVE "x" "y", FLIP "index",
## TIME_OVER, FORFEIT, REQUEST / ANSWER "kind" ("accept"), EXPEL, LEAVE_AFTER), an event for the room's users
## ("action" MINI_ROOM_EVENT_*) and the balloon over an owner for the map ("character_id", "balloon", {} for none).
const MINI_ROOM: int = CLONE_OP_BASE + 136
const MINI_ROOM_EVENT: int = CLONE_OP_BASE + 137
const MINI_ROOM_BALLOON: int = CLONE_OP_BASE + 138
const MINI_ROOM_OMOK: int = 1
const MINI_ROOM_MATCH_CARDS: int = 2
## A player shop's balloon (the same balloon message).
const MINI_ROOM_PLAYER_SHOP: int = 3
const MINI_ROOM_CREATE: int = 0
const MINI_ROOM_ENTER: int = 1
const MINI_ROOM_LEAVE: int = 2
const MINI_ROOM_CHAT: int = 3
const MINI_ROOM_READY: int = 4
const MINI_ROOM_START: int = 5
const MINI_ROOM_MOVE: int = 6
const MINI_ROOM_FLIP: int = 7
const MINI_ROOM_TIME_OVER: int = 8
const MINI_ROOM_FORFEIT: int = 9
const MINI_ROOM_REQUEST: int = 10
const MINI_ROOM_ANSWER: int = 11
const MINI_ROOM_EXPEL: int = 12
const MINI_ROOM_LEAVE_AFTER: int = 13
const MINI_ROOM_ASK_DRAW: int = 1
const MINI_ROOM_ASK_UNDO: int = 2
## Events: ENTERED (the room), ENTER_FAILED "reason", SEAT "slot" "user" ({} = left; "name"), CLOSED "reason", CHAT
## "slot" "name" "text", LINE "line" "name", READY "ready", STARTED "first" ("faces"), STONE "x" "y" "color",
## MOVE_REFUSED "double_three", FLIPPED "slot" "index" "face" "result" "pairs", TURN "slot", ASKED "kind", ANSWERED
## "kind" "accept", UNDONE "count" "turn", GAME_OVER "winner" "records".
const MINI_ROOM_EVENT_ENTERED: int = 0
const MINI_ROOM_EVENT_ENTER_FAILED: int = 1
const MINI_ROOM_EVENT_SEAT: int = 2
const MINI_ROOM_EVENT_CLOSED: int = 3
const MINI_ROOM_EVENT_CHAT: int = 4
const MINI_ROOM_EVENT_LINE: int = 5
const MINI_ROOM_EVENT_READY: int = 6
const MINI_ROOM_EVENT_STARTED: int = 7
const MINI_ROOM_EVENT_STONE: int = 8
const MINI_ROOM_EVENT_MOVE_REFUSED: int = 9
const MINI_ROOM_EVENT_FLIPPED: int = 10
const MINI_ROOM_EVENT_TURN: int = 11
const MINI_ROOM_EVENT_ASKED: int = 12
const MINI_ROOM_EVENT_ANSWERED: int = 13
const MINI_ROOM_EVENT_UNDONE: int = 14
const MINI_ROOM_EVENT_GAME_OVER: int = 15
## Enter / create refusals (social.md "Mini games" 4) and close reasons.
const MINI_ROOM_UNABLE: int = 0
const MINI_ROOM_WRONG_PASSWORD: int = 1
const MINI_ROOM_FULL: int = 2
const MINI_ROOM_CLOSED: int = 3
const MINI_ROOM_DEAD: int = 4
const MINI_ROOM_NOT_HERE: int = 5
const MINI_ROOM_LEFT: int = 10
const MINI_ROOM_EXPELLED: int = 11
const MINI_ROOM_CLOSED_BY_OWNER: int = 12
## Player shops (social.md "Player shops and hired merchants"): a request ("action" PLAYER_SHOP_*: CREATE "slot"
## "title", ENTER "shop_id", LEAVE, CHAT "text", ADD "tab" "slot" "bundles" "per_bundle" "price", TAKE_BACK "index",
## OPEN, CLOSE, BUY "index" "bundles", BAN "slot") and an event ("action" PLAYER_SHOP_EVENT_*: ENTERED (the shop),
## ENTER_FAILED "reason", SEAT "slot" "user" ("name"), CLOSED "reason", CHAT "slot" "name" "text", LISTINGS
## "listings", STATE "state", SOLD "sold" "total_sales" "total_received", RESULT "result").
const PLAYER_SHOP: int = CLONE_OP_BASE + 139
const PLAYER_SHOP_EVENT: int = CLONE_OP_BASE + 140
const PLAYER_SHOP_CREATE: int = 0
const PLAYER_SHOP_ENTER: int = 1
const PLAYER_SHOP_LEAVE: int = 2
const PLAYER_SHOP_CHAT: int = 3
const PLAYER_SHOP_ADD: int = 4
const PLAYER_SHOP_TAKE_BACK: int = 5
const PLAYER_SHOP_OPEN: int = 6
const PLAYER_SHOP_CLOSE: int = 7
const PLAYER_SHOP_BUY: int = 8
const PLAYER_SHOP_BAN: int = 9
const PLAYER_SHOP_EVENT_ENTERED: int = 0
const PLAYER_SHOP_EVENT_ENTER_FAILED: int = 1
const PLAYER_SHOP_EVENT_SEAT: int = 2
const PLAYER_SHOP_EVENT_CLOSED: int = 3
const PLAYER_SHOP_EVENT_CHAT: int = 4
const PLAYER_SHOP_EVENT_LISTINGS: int = 5
const PLAYER_SHOP_EVENT_STATE: int = 6
const PLAYER_SHOP_EVENT_SOLD: int = 7
const PLAYER_SHOP_EVENT_RESULT: int = 8
const PLAYER_SHOP_UNABLE: int = 0
const PLAYER_SHOP_NOT_HERE: int = 1
const PLAYER_SHOP_CLOSED: int = 2
const PLAYER_SHOP_FULL: int = 3
const PLAYER_SHOP_BANNED: int = 4
const PLAYER_SHOP_LEFT: int = 5
const PLAYER_SHOP_CLOSED_BY_OWNER: int = 6
const PLAYER_SHOP_RESULT_BOUGHT: int = 0
const PLAYER_SHOP_RESULT_SOLD_OUT: int = 1
const PLAYER_SHOP_RESULT_NO_MESOS: int = 2
const PLAYER_SHOP_RESULT_SELLER_CAP: int = 3
const PLAYER_SHOP_RESULT_FULL: int = 4
const PLAYER_SHOP_RESULT_STATE: int = 5
const PLAYER_SHOP_RESULT_CANT_TRADE: int = 6
## The room's system lines (SP 482-496).
const MINI_ROOM_LINE_STARTED: int = 0
const MINI_ROOM_LINE_TURN: int = 1
const MINI_ROOM_LINE_FORFEITED: int = 2
const MINI_ROOM_LINE_HANDICAP: int = 3
const MINI_ROOM_LINE_EXPELLED: int = 4
const MINI_ROOM_LINE_LEAVE_AFTER: int = 5
const MINI_ROOM_LINE_LEAVE_AFTER_CANCELLED: int = 6
const MINI_ROOM_LINE_MATCHED: int = 7
const FAME_RESULT_GIVEN: int = 0
const FAME_RESULT_BAD_NAME: int = 1
const FAME_RESULT_LOW_LEVEL: int = 2
const FAME_RESULT_TODAY: int = 3
const FAME_RESULT_THIS_MONTH: int = 4
const FAME_RESULT_RECEIVED: int = 5
const BUDDY_RESULT_SENT: int = 0
const BUDDY_RESULT_DECLINED: int = 1
const BUDDY_RESULT_LIST_FULL: int = 2
const BUDDY_RESULT_THEIR_LIST_FULL: int = 3
const BUDDY_RESULT_ALREADY_BUDDY: int = 4
const BUDDY_RESULT_ALREADY_WAITING: int = 5
const BUDDY_RESULT_SELF: int = 6
const BUDDY_RESULT_GM: int = 7
const BUDDY_RESULT_NOT_REGISTERED: int = 8
const BUDDY_RESULT_BLACKLISTED: int = 9
## The target's Friend Requests option is off: its client declined on its own (SP 4675).
const BUDDY_RESULT_NOT_ACCEPTING: int = 10
const PARTY_CREATE: int = 0
const PARTY_INVITE_PLAYER: int = 1
const PARTY_LEAVE: int = 2
const PARTY_EXPEL: int = 3
const PARTY_CHANGE_LEADER: int = 4
const PARTY_SET_LOOT: int = 5
const INVITE_DECLINED: int = 0
const INVITE_ACCEPTED: int = 1
## The invitee's client refused on its own: a dialog was open or the same invite is pending.
const INVITE_BUSY: int = 2
## The invitee's client refused on its own: its "accept party invites" option is off (or the inviter is blacklisted).
const INVITE_BLOCKED: int = 3
const PARTY_RESULT_CREATED: int = 0
const PARTY_RESULT_ALREADY_IN: int = 1
const PARTY_RESULT_NOT_IN: int = 2
const PARTY_RESULT_NOT_LEADER: int = 3
const PARTY_RESULT_FULL: int = 4
const PARTY_RESULT_NOT_FOUND: int = 5
const PARTY_RESULT_INVITEE_IN_PARTY: int = 6
const PARTY_RESULT_INVITED_SELF: int = 7
const PARTY_RESULT_INVITE_SENT: int = 8
const PARTY_RESULT_DECLINED: int = 9
const PARTY_RESULT_BUSY: int = 10
const PARTY_RESULT_BLOCKED: int = 11
const PARTY_RESULT_JOINED: int = 12
const PARTY_RESULT_LEFT: int = 13
const PARTY_RESULT_EXPELLED: int = 14
const PARTY_RESULT_DISBANDED: int = 15
const PARTY_RESULT_LEADER_CHANGED: int = 16
const PARTY_RESULT_LOOT_CHANGED: int = 17
const PARTY_RESULT_CANNOT_CHANGE_LEADER: int = 18
const PARTY_RESULT_ALREADY_INVITED: int = 19
const CHANNEL_CHANGE_REFUSED: int = CLONE_OP_BASE + 89
const CHANNEL_CHANGED: int = CLONE_OP_BASE + 90
const FIELD_EFFECT_SUMMON: int = 0
const FIELD_EFFECT_TREMBLE: int = 1
const FIELD_EFFECT_OBJECT_SHOW: int = 2
const FIELD_EFFECT_OBJECT_HIDE: int = 3
const FIELD_EFFECT_SCREEN: int = 4
const FIELD_EFFECT_SOUND: int = 7
const SHIP_DOCKED: int = 0
const SHIP_AWAY: int = 2
## QUEST_ACTION actions.
const QUEST_RESTORE_ITEM: int = 0
const QUEST_START: int = 1
const QUEST_COMPLETE: int = 2
const QUEST_FORFEIT: int = 3
## A quest's start, end or fail script (quests.md 4-6).
const QUEST_START_SCRIPT: int = 4
const QUEST_END_SCRIPT: int = 5
const QUEST_FAIL_SCRIPT: int = 6
const QUEST_SUCCESS_ACK: int = 7
## QUEST_RESULT codes (CW numbering).
const QUEST_TIMERS_STARTED: int = 8
const QUEST_TIMERS_ENDED: int = 9
const QUEST_SUCCESS: int = 12
const QUEST_UNKNOWN_ERROR: int = 13
const QUEST_INVENTORY_FULL: int = 14
const QUEST_NO_MESOS: int = 15
const QUEST_MESO_CAP: int = 16
const QUEST_EXPIRED: int = 20

## Chat flags (decomp/notes/research_passes/social_chat.md): bit 0 logs the line, bit 1 shows the balloon. The
## client always sends both; the server sends both for normal chat.
const CHAT_LOG: int = 1
const CHAT_BALLOON: int = 2

## MESSAGE types.
const MESSAGE_DROP_PICKUP: int = 0
const MESSAGE_INC_EXP: int = 3
## SP gained ("job" and "sp"; decomp/spec/exp.md 16).
const MESSAGE_INC_SP: int = 4
## Fame and mesos gained or lost (quest rewards and costs; the chat log, gray).
const MESSAGE_INC_FAME: int = 5
const MESSAGE_INC_MESO: int = 6

## MOB_ENTER_FIELD appear types: placed or respawned normally, or summoned by a mob skill (its effect number,
## ≥ 0, is sent instead).
const APPEAR_NORMAL: int = -1
const APPEAR_REGEN: int = -2
const APPEAR_REVIVED: int = -3

## MOB_LEAVE_FIELD dead types: removed quietly, or killed (the death animation plays).
const DEAD_REMOVED: int = 0
const DEAD_KILLED: int = 1

## MOB_CHANGE_CONTROLLER levels: released, controlled, controlled and chasing the controller.
const CONTROL_RELEASE: int = 0
const CONTROL: int = 1
const CONTROL_CHASE: int = 2

## DROP_ENTER_FIELD enter types: a new drop (arc and sound), or one already on the ground.
const DROP_ENTER_NEW: int = 1
const DROP_ENTER_EXISTING: int = 2
## Drop owner types: the owner only, the party, anyone.
const OWN_OWNER: int = 0
const OWN_PARTY: int = 1
const OWN_FREE: int = 2
## DROP_LEAVE_FIELD types: expired (fades), picked up (flies to the character).
const DROP_LEAVE_EXPIRE: int = 0
const DROP_LEAVE_PICKED_UP: int = 2
## Picked up by the owner's pet (drops.md 5: character id and pet index): flies to the pet.
const DROP_LEAVE_PET: int = 5

## Pickup result types (MESSAGE_DROP_PICKUP): mesos, an item, "can't get any more items", "can't pick up".
const PICKUP_MESOS: int = 1
const PICKUP_ITEM: int = 0
const PICKUP_INVENTORY_FULL: int = -1
const PICKUP_UNAVAILABLE: int = -2


## A mob enters the field: object [param mob_id] of template [param template_id] at ([param x], [param y]) on
## [param foothold_id], facing right when [param facing_right], with its home point, [param appear_type] and its
## [param option] (a revived mob's parent id; a summon's delay).
static func mob_enter_field(
	mob_id: int,
	template_id: int,
	x: int,
	y: int,
	foothold_id: int,
	facing_right: bool,
	home_x: int,
	home_y: int,
	home_foothold_id: int,
	appear_type: int,
	hp: int,
	option: int = 0,
) -> Dictionary:
	return {
		"op": MOB_ENTER_FIELD,
		"id": mob_id,
		"template_id": template_id,
		"x": x,
		"y": y,
		"foothold_id": foothold_id,
		"facing_right": facing_right,
		"home_x": home_x,
		"home_y": home_y,
		"home_foothold_id": home_foothold_id,
		"appear_type": appear_type,
		"hp": hp,
		"option": option,
	}


static func mob_leave_field(mob_id: int, dead_type: int) -> Dictionary:
	return { "op": MOB_LEAVE_FIELD, "id": mob_id, "dead_type": dead_type }


static func mob_change_controller(mob_id: int, level: int) -> Dictionary:
	return { "op": MOB_CHANGE_CONTROLLER, "id": mob_id, "level": level }


## The answer to a move: whether the mob may attack next, its MP, and a skill it should use (0 for none).
static func mob_ctrl_ack(mob_id: int, attack_allowed: bool, mp: int, skill_id: int, skill_level: int) -> Dictionary:
	return {
		"op": MOB_CTRL_ACK,
		"id": mob_id,
		"attack_allowed": attack_allowed,
		"mp": mp,
		"skill_id": skill_id,
		"skill_level": skill_level,
	}


static func join(stats: Dictionary, equipment: Array[int], items: Dictionary[int, int]) -> Dictionary:
	return { "op": JOIN, "stats": stats, "equipment": equipment, "items": items }


static func login(account_name: String, password: String) -> Dictionary:
	return { "op": LOGIN, "account": account_name, "password": password }


static func login_result(result: int, account_id: int = 0, account_name: String = "", gm: bool = false) -> Dictionary:
	return { "op": LOGIN_RESULT, "result": result, "account_id": account_id, "account": account_name, "gm": gm }


static func world_list_request() -> Dictionary:
	return { "op": WORLD_LIST_REQUEST }


## [param worlds]: each {"id", "name", "flag", "event_message", "channels": [{"id", "name", "load"}]} (the load
## as in [method channel_status]).
static func world_list(worlds: Array, last_world: int) -> Dictionary:
	return { "op": WORLD_LIST, "worlds": worlds, "last_world": last_world }


static func world_select(world: int) -> Dictionary:
	return { "op": WORLD_SELECT, "world": world }


## [param channels]: each {"id", "load" (the gauge fill, 0..58 px), "status" (0 normal, 1 unselectable, 2 closed)};
## empty when the world can't be picked.
static func channel_status(world: int, channels: Array) -> Dictionary:
	return { "op": CHANNEL_STATUS, "world": world, "channels": channels }


static func change_channel(channel: int) -> Dictionary:
	return { "op": CHANGE_CHANNEL, "channel": channel }


static func channel_change_refused(reason: int) -> Dictionary:
	return { "op": CHANNEL_CHANGE_REFUSED, "reason": reason }


## [param chase]: where the character stands (x, y), overriding the portal on arrival (field.md "Entering a map" 2).
static func channel_changed(channel: int, map_id: int, portal_name: String, chase: Vector2i) -> Dictionary:
	return {
		"op": CHANNEL_CHANGED,
		"channel": channel,
		"map_id": map_id,
		"portal_name": portal_name,
		"x": chase.x,
		"y": chase.y,
	}


static func channel_select(world: int, channel: int) -> Dictionary:
	return { "op": CHANNEL_SELECT, "world": world, "channel": channel }


## [param characters]: the list entries ([method LoginServer.make_entry]), in display order.
## The character list; "server_time" is the server's clock (Unix seconds) when sent, which the deletion countdowns
## count against.
static func character_list(result: int, characters: Array, last_selected: int, slots: int) -> Dictionary:
	return {
		"op": CHARACTER_LIST,
		"result": result,
		"characters": characters,
		"last_selected": last_selected,
		"slots": slots,
		"server_time": int(Time.get_unix_time_from_system()),
	}


static func name_check(character_name: String) -> Dictionary:
	return { "op": NAME_CHECK, "name": character_name }


static func name_check_result(character_name: String, result: int) -> Dictionary:
	return { "op": NAME_CHECK_RESULT, "name": character_name, "result": result }


## [param choice]: "name", "gender", "skin", "face", "hair", "top", "bottom", "shoes", "weapon", "strength",
## "dexterity", "intelligence", "luck".
static func create_character(choice: Dictionary) -> Dictionary:
	var message: Dictionary = choice.duplicate()
	message["op"] = CREATE_CHARACTER
	return message


static func create_result(result: int, entry: Dictionary = { }) -> Dictionary:
	return { "op": CREATE_RESULT, "result": result, "character": entry }


static func delete_request(op: int, character_id: int) -> Dictionary:
	return { "op": op, "character_id": character_id }


## [param reserved_at]: the reservation's unix time (0 when cancelled or deleted).
static func delete_result(character_id: int, result: int, reserved_at: int = 0) -> Dictionary:
	return { "op": DELETE_RESULT, "character_id": character_id, "result": result, "reserved_at": reserved_at }


static func select_character(character_id: int) -> Dictionary:
	return { "op": SELECT_CHARACTER, "character_id": character_id }


static func select_result(result: int, character_id: int = 0, map_id: int = 0) -> Dictionary:
	return { "op": SELECT_RESULT, "result": result, "character_id": character_id, "map_id": map_id }


static func logout() -> Dictionary:
	return { "op": LOGOUT }


## [param appearance]: {"skin", "face", "hair"} (empty: the client keeps its own look).
## [param channel]: the channel the character is on (0-based).
static func character_data(stats: Dictionary, appearance: Dictionary = { }, channel: int = 0) -> Dictionary:
	return { "op": CHARACTER_DATA, "stats": stats, "appearance": appearance, "channel": channel }


static func joined(character_id: int) -> Dictionary:
	return { "op": JOINED, "character_id": character_id }


static func debug_spawn_mob(template_id: int, x: int, y: int, foothold_id: int) -> Dictionary:
	return { "op": DEBUG_SPAWN_MOB, "template_id": template_id, "x": x, "y": y, "foothold_id": foothold_id }


static func scroll(scroll_slot: int, tab: int, position: int) -> Dictionary:
	return { "op": SCROLL, "scroll_slot": scroll_slot, "tab": tab, "position": position }


static func scroll_result(character_id: int, result: int, scroll_id: int, equip_id: int) -> Dictionary:
	return {
		"op": SCROLL_RESULT,
		"character_id": character_id,
		"result": result,
		"scroll_id": scroll_id,
		"equip_id": equip_id,
	}


## The server's damage on a mob (mobs.md 12): a negative [param damage] is a heal, shown as a blue number.
static func mob_damaged(mob_id: int, damage: int) -> Dictionary:
	return { "op": MOB_DAMAGED, "id": mob_id, "damage": damage }


## A mob skill's art played once on a mob (mobs.md 12): [param reason] = the skill id | level << 16.
static func mob_affected(mob_id: int, reason: int) -> Dictionary:
	return { "op": MOB_AFFECTED, "id": mob_id, "reason": reason }


static func mob_hp_indicator(mob_id: int, percent: int) -> Dictionary:
	return { "op": MOB_HP_INDICATOR, "id": mob_id, "percent": percent }


## A drop enters the field: an item (or [param meso] mesos when non-zero) landing at ([param x], [param y]),
## flying there from ([param from_x], [param from_y]) after [param delay_ms].
static func drop_enter_field(
	enter_type: int,
	drop_id: int,
	item_id: int,
	meso: int,
	owner_id: int,
	own_type: int,
	x: int,
	y: int,
	source_id: int,
	from_x: int,
	from_y: int,
	delay_ms: int,
) -> Dictionary:
	return {
		"op": DROP_ENTER_FIELD,
		"enter_type": enter_type,
		"id": drop_id,
		"item_id": item_id,
		"meso": meso,
		"owner_id": owner_id,
		"own_type": own_type,
		"x": x,
		"y": y,
		"source_id": source_id,
		"from_x": from_x,
		"from_y": from_y,
		"delay_ms": delay_ms,
	}


static func drop_leave_field(drop_id: int, leave_type: int, character_id: int = 0) -> Dictionary:
	return { "op": DROP_LEAVE_FIELD, "id": drop_id, "type": leave_type, "character_id": character_id }


## Changed character stats, by [CharacterStats] property name (e.g. "hp", "experience", "level").
## Changed character stats; [param exclusive] clears the client's pending exclusive request (it must be set after
## an item use, or the client blocks every later use: decomp/spec/items.md "Client and server").
static func stat_changed(stats: Dictionary, exclusive: bool = false) -> Dictionary:
	return { "op": STAT_CHANGED, "stats": stats, "exclusive": exclusive }


## Item [param item_id]'s cooldown (or its shared group's) started, lasting [param duration_ms], or ended
## ([param removed]).
static func item_cooldown(item_id: int, removed: bool, duration_ms: int = 0) -> Dictionary:
	return { "op": ITEM_COOLDOWN, "item_id": item_id, "removed": removed, "duration_ms": duration_ms }


## Gathers ([param op] [constant GATHER_ITEMS]) or sorts ([constant SORT_ITEMS]) inventory [param tab].
static func arrange_items(op: int, tab: int) -> Dictionary:
	return { "op": op, "tab": tab }


## Asks for HP regeneration while standing still in [param action] (a CW action id, −1 for others) at ([param x],
## [param y]).
static func hp_regen(action: int, x: int, y: int) -> Dictionary:
	return { "op": HP_REGEN, "action": action, "x": x, "y": y }


static func mp_regen() -> Dictionary:
	return { "op": MP_REGEN }


static func exp_changed(delta: int) -> Dictionary:
	return { "op": EXP_CHANGED, "delta": delta }


static func safety_charm_used(item_id: int) -> Dictionary:
	return { "op": SAFETY_CHARM_USED, "item_id": item_id }


static func death_dialog(on_the_spot: bool) -> Dictionary:
	return { "op": DEATH_DIALOG, "on_the_spot": on_the_spot }


## Moves the character to map [param map_id] (at [param portal_name], "" for the spawn point).
static func set_field(map_id: int, portal_name: String = "") -> Dictionary:
	return { "op": SET_FIELD, "map_id": map_id, "portal_name": portal_name }


static func revive_in_town() -> Dictionary:
	return { "op": TRANSFER_FIELD, "target": TRANSFER_REVIVE, "portal_name": "" }


## Uses portal [param portal_name] of the current map, the character at ([param x], [param y]).
static func transfer_field(portal_name: String, x: int, y: int) -> Dictionary:
	return { "op": TRANSFER_FIELD, "target": TRANSFER_BY_PORTAL, "portal_name": portal_name, "x": x, "y": y }


static func script_portal(portal_name: String, x: int, y: int) -> Dictionary:
	return { "op": SCRIPT_PORTAL, "portal_name": portal_name, "x": x, "y": y }


## A refused transfer: [param reason] (TRANSFER_* constants) and, for reasons 3 and 5, [param text].
static func transfer_ignored(reason: int, text: String = "") -> Dictionary:
	return { "op": TRANSFER_IGNORED, "reason": reason, "text": text }


## Shop [param npc_id] opens (or its lists change) with [param goods]: per row {"item_id", "price", "quantity" (the
## bundle), "unit_price" (stars and bullets), "max_per_slot", "level_limit"}; and [param buy_back], the stacks sold
## to it this session: per row {"item_id", "count", "price"} (what selling paid, and what buying back costs).
static func shop_open(npc_id: int, goods: Array, buy_back: Array = [], town_background: int = 0) -> Dictionary:
	return {
		"op": SHOP_OPEN,
		"npc_id": npc_id,
		"goods": goods,
		"buy_back": buy_back,
		"town_background": town_background,
	}


## Buys back row [param index] of the buy-back list.
static func shop_buy_back(index: int) -> Dictionary:
	return { "op": SHOP_REQUEST, "type": SHOP_BUY_BACK, "index": index }


## Buys [param quantity] of row [param index] ([param item_id]).
static func shop_buy(index: int, item_id: int, quantity: int) -> Dictionary:
	return { "op": SHOP_REQUEST, "type": SHOP_BUY, "index": index, "item_id": item_id, "quantity": quantity }


## Sells [param quantity] from [param tab] slot [param slot] ([param item_id]).
static func shop_sell(tab: int, slot: int, item_id: int, quantity: int) -> Dictionary:
	return { "op": SHOP_REQUEST, "type": SHOP_SELL, "tab": tab, "slot": slot, "item_id": item_id, "quantity": quantity }


## Recharges the stars or bullets in Use slot [param slot].
static func shop_recharge(slot: int) -> Dictionary:
	return { "op": SHOP_REQUEST, "type": SHOP_RECHARGE, "slot": slot }


static func shop_close() -> Dictionary:
	return { "op": SHOP_REQUEST, "type": SHOP_CLOSE }


## A shop result [param code] ([param level] for the level-limit codes).
static func shop_result(code: int, level: int = 0) -> Dictionary:
	return { "op": SHOP_RESULT, "code": code, "level": level }


## A storage result [param code]; with [param contents] (from [method ServerStorage.get_contents]: "npc_id",
## "slots", "mesos", "items" per tab) for the codes that carry them.
static func storage_result(code: int, contents: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": STORAGE_RESULT, "code": code }
	message.merge(contents)
	return message


## Takes the item at [param index] of the stored [param tab] items ([param quantity] of a stack).
static func storage_get(tab: int, index: int, quantity: int) -> Dictionary:
	return { "op": STORAGE_REQUEST, "type": STORAGE_GET, "tab": tab, "index": index, "quantity": quantity }


## Stores [param quantity] from [param tab] slot [param slot] ([param item_id]).
static func storage_put(tab: int, slot: int, item_id: int, quantity: int) -> Dictionary:
	return {
		"op": STORAGE_REQUEST,
		"type": STORAGE_PUT,
		"tab": tab,
		"slot": slot,
		"item_id": item_id,
		"quantity": quantity,
	}


static func storage_sort() -> Dictionary:
	return { "op": STORAGE_REQUEST, "type": STORAGE_SORT }


## Moves mesos: [param amount] > 0 withdraws, < 0 deposits.
static func storage_mesos(amount: int) -> Dictionary:
	return { "op": STORAGE_REQUEST, "type": STORAGE_MESOS, "amount": amount }


static func storage_close() -> Dictionary:
	return { "op": STORAGE_REQUEST, "type": STORAGE_CLOSE }


## A quest request: [param action] (QUEST_* above) on [param quest_id] at NPC [param npc_id] ([param x], [param y] the
## character), [param selection] the chosen reward item (−1 for none).
static func quest_action(
	action: int,
	quest_id: int,
	npc_id: int = 0,
	x: int = 0,
	y: int = 0,
	selection: int = -1,
) -> Dictionary:
	return {
		"op": QUEST_ACTION,
		"action": action,
		"quest_id": quest_id,
		"npc_id": npc_id,
		"x": x,
		"y": y,
		"selection": selection,
	}


## Quest [param quest_id]'s record became [param state] ([enum QuestRecords.State]) with [param value].
static func quest_record(quest_id: int, state: int, value: Variant) -> Dictionary:
	return { "op": QUEST_RECORD, "quest_id": quest_id, "state": state, "value": value }


## A quest result [param code]; success carries the NPC and the next quest.
static func quest_result(code: int, quest_id: int = 0, npc_id: int = 0, next_quest: int = 0) -> Dictionary:
	return { "op": QUEST_RESULT, "code": code, "quest_id": quest_id, "npc_id": npc_id, "next_quest": next_quest }


static func teleport_report(from: PortalData, to: PortalData, collision: bool) -> Dictionary:
	return {
		"op": TELEPORT_REPORT,
		"from": from.portal_name,
		"to": to.portal_name,
		"from_x": from.x,
		"from_y": from.y,
		"to_x": to.x,
		"to_y": to.y,
		"collision": collision,
	}


static func ship_request() -> Dictionary:
	return { "op": SHIP_REQUEST }


static func ship_state(state: int) -> Dictionary:
	return { "op": SHIP_STATE, "state": state, "value": 0 }


## The ship arriving (12, 6) or leaving (8, 2).
static func ship_move(arriving: bool) -> Dictionary:
	return { "op": SHIP_MOVE, "target": 12 if arriving else 8, "value": 6 if arriving else 2 }


## Sits on seat [param seat_id] or chair [param chair_id] (both none: stands up).
static func sit(seat_id: int, chair_id: int) -> Dictionary:
	return { "op": SIT, "seat_id": seat_id, "chair_id": chair_id }


static func sit_result(seat_id: int, chair_id: int) -> Dictionary:
	return { "op": SIT_RESULT, "seat_id": seat_id, "chair_id": chair_id }


static func reactor_enter(object_id: int, template_id: int, state: int, x: int, y: int, flipped: bool) -> Dictionary:
	return {
		"op": REACTOR_ENTER,
		"object_id": object_id,
		"template_id": template_id,
		"state": state,
		"x": x,
		"y": y,
		"flipped": flipped,
	}


static func reactor_change(
	object_id: int,
	state: int,
	x: int,
	y: int,
	hit_delay: int,
	event: int,
	next_hit_ms: int,
	owner_id: int,
) -> Dictionary:
	return {
		"op": REACTOR_CHANGE,
		"object_id": object_id,
		"state": state,
		"x": x,
		"y": y,
		"hit_delay": hit_delay,
		"event": event,
		"next_hit_ms": next_hit_ms,
		"owner_id": owner_id,
	}


static func reactor_leave(object_id: int, state: int, x: int, y: int) -> Dictionary:
	return { "op": REACTOR_LEAVE, "object_id": object_id, "state": state, "x": x, "y": y }


## A reactor hit: option = (on a foothold << 1) | facing left; [param delay] ms until it lands.
static func reactor_hit(object_id: int, option: int, delay: int, skill_id: int) -> Dictionary:
	return { "op": REACTOR_HIT, "object_id": object_id, "option": option, "delay": delay, "skill_id": skill_id }


## A timer of [param seconds] (clock type 2).
static func clock_timer(seconds: int) -> Dictionary:
	return { "op": CLOCK, "type": CLOCK_TIMER, "seconds": seconds }


## The time of day for the map clock (clock type 1).
static func clock_time_of_day(hour: int, minute: int, second: int) -> Dictionary:
	return { "op": CLOCK, "type": CLOCK_TIME_OF_DAY, "hour": hour, "minute": minute, "second": second }


static func clock_destroy() -> Dictionary:
	return { "op": CLOCK_DESTROY }


## Every quest record: started (id → progress) and completed (id → time).
static func quest_records(started: Dictionary, completed: Dictionary, ex: Dictionary = { }) -> Dictionary:
	return {
		"op": QUEST_RECORDS,
		"started": started.duplicate(),
		"completed": completed.duplicate(),
		"ex": ex.duplicate(),
	}


static func craft(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": CRAFT, "action": action }
	message.merge(extra)
	return message


static func craft_result(action: int, code: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": CRAFT_RESULT, "action": action, "code": code }
	message.merge(extra)
	return message


static func cash_shop(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": CASH_SHOP, "action": action }
	message.merge(extra)
	return message


static func cash_shop_event(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": CASH_SHOP_EVENT, "action": action }
	message.merge(extra)
	return message


static func pet(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": PET, "action": action }
	message.merge(extra)
	return message


static func pet_event(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": PET_EVENT, "action": action }
	message.merge(extra)
	return message


static func housing(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": HOUSING, "action": action }
	message.merge(extra)
	return message


static func housing_event(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": HOUSING_EVENT, "action": action }
	message.merge(extra)
	return message


static func beauty_album(action: int, tab: int, slot: int) -> Dictionary:
	return { "op": BEAUTY_ALBUM, "action": action, "tab": tab, "slot": slot }


static func beauty_album_state(action: int, result: int, tab: int, album: Dictionary) -> Dictionary:
	return { "op": BEAUTY_ALBUM_STATE, "action": action, "result": result, "tab": tab, "album": album.duplicate(true) }


static func appearance_changed(values: Dictionary) -> Dictionary:
	return { "op": APPEARANCE, "appearance": values }


static func profession(skill_id: int, level: int, points: int, leveled: bool) -> Dictionary:
	return { "op": PROFESSION, "skill_id": skill_id, "level": level, "exp": points, "leveled": leveled }


static func quest_ex(quest_id: int, value: String) -> Dictionary:
	return { "op": QUEST_EX, "quest_id": quest_id, "value": value }


static func notice_line(text: String) -> Dictionary:
	return { "op": NOTICE_LINE, "text": text }


static func citizenship_effect(type: int, town: int, amount: int) -> Dictionary:
	return { "op": USER_EFFECT, "type": type, "town": town, "amount": amount }


static func ability_up(stat: String, amount: int) -> Dictionary:
	return { "op": ABILITY_UP, "stat": stat, "amount": amount }


## [param settings] travel as plain data ([method KeySettingsData.to_data]).
static func key_map(settings: KeySettingsData) -> Dictionary:
	return { "op": KEY_MAP, "settings": settings.to_data() }


static func change_key_map(preset: int, changes: Dictionary) -> Dictionary:
	return { "op": CHANGE_KEY_MAP, "preset": preset, "changes": changes }


static func select_key_preset(preset: int) -> Dictionary:
	return { "op": SELECT_KEY_PRESET, "preset": preset }


static func key_preset(preset: int) -> Dictionary:
	return { "op": KEY_PRESET, "preset": preset }


static func change_quick_slot_keys(keys: Array[int]) -> Dictionary:
	return { "op": CHANGE_QUICK_SLOT_KEYS, "keys": keys }


static func go_to_select(token: String, world: int, channel: int) -> Dictionary:
	return { "op": GO_TO_SELECT, "token": token, "world": world, "channel": channel }


static func portable_storage(slot: int) -> Dictionary:
	return { "op": PORTABLE_STORAGE, "slot": slot }


static func effect_item_use(item_id: int, slot: int) -> Dictionary:
	return { "op": EFFECT_ITEM_USE, "item_id": item_id, "slot": slot }


static func effect_item(character_id: int, item_id: int) -> Dictionary:
	return { "op": EFFECT_ITEM, "character_id": character_id, "item_id": item_id }


static func script_item(tab: int, slot: int, item_id: int) -> Dictionary:
	return { "op": SCRIPT_ITEM, "tab": tab, "slot": slot, "item_id": item_id }


static func notice(text: String) -> Dictionary:
	return { "op": NOTICE, "text": text }


static func chat_line(text: String, type: int) -> Dictionary:
	return { "op": CHAT_LINE, "text": text, "type": type }


static func inventory_slots(counts: Dictionary) -> Dictionary:
	return { "op": INVENTORY_SLOTS, "counts": counts.duplicate() }


static func stat_reset(slot: int, item_id: int) -> Dictionary:
	return { "op": STAT_RESET, "slot": slot, "item_id": item_id }


static func stat_reset_result(item_id: int, success: bool) -> Dictionary:
	return { "op": STAT_RESET_RESULT, "item_id": item_id, "success": success }


static func weather_use(slot: int, item_id: int, text: String) -> Dictionary:
	return { "op": WEATHER_USE, "slot": slot, "item_id": item_id, "text": text }


static func weather(item_id: int, character_name: String = "", text: String = "", seconds: int = 0) -> Dictionary:
	return { "op": WEATHER, "item_id": item_id, "name": character_name, "text": text, "seconds": seconds }


static func auto_screenshot(delay_ms: int) -> Dictionary:
	return { "op": AUTO_SCREENSHOT, "delay_ms": delay_ms }


static func set_pet_potion(kind: int, item_id: int) -> Dictionary:
	return { "op": SET_PET_POTION, "kind": kind, "item_id": item_id }


static func skill_up(skill_id: int, count: int) -> Dictionary:
	return { "op": SKILL_UP, "skill_id": skill_id, "count": count }


static func skill_changed(skills: Dictionary, exclusive: bool = false) -> Dictionary:
	return { "op": SKILL_CHANGED, "skills": skills, "exclusive": exclusive }


static func use_item(slot: int, item_id: int) -> Dictionary:
	return { "op": USE_ITEM, "slot": slot, "item_id": item_id }


## [param in_chat]: the base line goes to the chat log instead of the side messages (quest rewards; exp.md 4).
## [param party]: the party bonus ("Bonus EXP for PARTY", exp.md 4), 0 for none.
static func inc_exp(amount: int, white: bool, in_chat: bool = false, party: int = 0) -> Dictionary:
	return { "op": MESSAGE, "type": MESSAGE_INC_EXP, "exp": amount, "white": white, "in_chat": in_chat, "party": party }


static func inc_meso(amount: int) -> Dictionary:
	return { "op": MESSAGE, "type": MESSAGE_INC_MESO, "amount": amount }


static func inc_fame(amount: int) -> Dictionary:
	return { "op": MESSAGE, "type": MESSAGE_INC_FAME, "amount": amount }


static func quest_items_effect(entries: Array) -> Dictionary:
	return { "op": USER_EFFECT, "type": USER_EFFECT_QUEST_ITEMS, "entries": entries }


## User effect 8 with no items (quests.md 1c): [param message] for the side messages when not empty, and
## Effect/Quest.img/[param effect] as a free effect on the character when ≥ 0 (no sound).
static func quest_effect(message: String, effect: int) -> Dictionary:
	return { "op": USER_EFFECT, "type": USER_EFFECT_QUEST_ITEMS, "entries": [], "message": message, "effect": effect }


static func inc_sp(job: int, sp: int) -> Dictionary:
	return { "op": MESSAGE, "type": MESSAGE_INC_SP, "job": job, "sp": sp }


static func pickup_result(result: int, item_id: int = 0, count: int = 0) -> Dictionary:
	return { "op": MESSAGE, "type": MESSAGE_DROP_PICKUP, "result": result, "item_id": item_id, "count": count }


## The character's inventory now holds [param slots] in [param tab] (slot index → [item id, count]);
## [param exclusive] clears the client's pending exclusive request, like the stat change's flag.
static func inventory_operation(tab: int, slots: Dictionary, exclusive: bool = false) -> Dictionary:
	return { "op": INVENTORY_OPERATION, "tab": tab, "slots": slots, "exclusive": exclusive }


## [param at]: where the character appears ({"x", "y", "action", "foothold"}; empty when unknown).
static func enter_field(map_id: int, at: Dictionary = { }) -> Dictionary:
	return { "op": ENTER_FIELD, "map_id": map_id, "at": at }


## [param info]: {"character_id", "name", "level", "job", "gender", "look", "x", "y", "action", "foothold"}.
static func user_enter(info: Dictionary) -> Dictionary:
	var message: Dictionary = info.duplicate()
	message["op"] = USER_ENTER
	return message


static func user_leave(character_id: int) -> Dictionary:
	return { "op": USER_LEAVE, "character_id": character_id }


## [param path]: the flushed elements ([method MovePath.Element.to_array]).
static func user_move(path: Array) -> Dictionary:
	return { "op": USER_MOVE, "path": path }


static func user_moved(character_id: int, path: Array) -> Dictionary:
	return { "op": USER_MOVED, "character_id": character_id, "path": path }


static func user_effect_remote(character_id: int, type: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": USER_EFFECT_REMOTE, "character_id": character_id, "type": type }
	message.merge(extra)
	return message


static func user_temporary_set(character_id: int, stats: Dictionary) -> Dictionary:
	return { "op": USER_TEMPORARY_SET, "character_id": character_id, "stats": stats }


static func user_temporary_reset(character_id: int, stats: Array) -> Dictionary:
	return { "op": USER_TEMPORARY_RESET, "character_id": character_id, "stats": stats }


static func user_attack(character_id: int, attack_message: Dictionary) -> Dictionary:
	var relayed: Dictionary = attack_message.duplicate(true)
	relayed["type"] = int(attack_message["op"])
	relayed["op"] = USER_ATTACK
	relayed["character_id"] = character_id
	return relayed


static func user_hurt(character_id: int, hit_message: Dictionary) -> Dictionary:
	return {
		"op": USER_HURT,
		"character_id": character_id,
		"damage": int(hit_message.get("damage", 0)),
		"result": int(hit_message.get("result", HIT_RESULT_HIT)),
		"mob_id": int(hit_message.get("mob_id", 0)),
		"attack": int(hit_message.get("attack", -1)),
	}


static func party_request(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": PARTY_REQUEST, "action": action }
	message.merge(extra)
	return message


static func party_reply(inviter_id: int, answer: int) -> Dictionary:
	return { "op": PARTY_REPLY, "inviter_id": inviter_id, "answer": answer }


## [param party]: [method ServerParty.describe]'s, or empty when the character has no party.
static func party_data(party: Dictionary) -> Dictionary:
	return { "op": PARTY_DATA, "party": party }


static func party_result(result: int, name: String = "", character_id: int = 0, flag: bool = false) -> Dictionary:
	return { "op": PARTY_RESULT, "result": result, "name": name, "character_id": character_id, "flag": flag }


static func party_invite(inviter_id: int, inviter_name: String, level: int, job: int) -> Dictionary:
	return { "op": PARTY_INVITE, "inviter_id": inviter_id, "name": inviter_name, "level": level, "job": job }


static func whisper(target: String, text: String) -> Dictionary:
	return { "op": WHISPER, "target": target, "text": text }


## [param blocked]: the target blacklisted the sender (or blocks whispers).
static func whisper_result(target: String, found: bool, blocked: bool = false) -> Dictionary:
	return { "op": WHISPER_RESULT, "target": target, "found": found, "blocked": blocked }


static func whisper_in(
	sender_name: String,
	channel: int,
	channel_name: String,
	same_channel: bool,
	text: String,
	from_gm: bool = false,
) -> Dictionary:
	return {
		"op": WHISPER_IN,
		"name": sender_name,
		"channel": channel,
		"channel_name": channel_name,
		"same_channel": same_channel,
		"text": text,
		"gm": from_gm,
	}


static func whisper_block(sender_name: String) -> Dictionary:
	return { "op": WHISPER_BLOCK, "name": sender_name }


static func find(target: String) -> Dictionary:
	return { "op": FIND, "target": target }


static func find_result(target: String, kind: int, map_id: int = 0, channel: int = -1) -> Dictionary:
	return { "op": FIND_RESULT, "target": target, "kind": kind, "map_id": map_id, "channel": channel }


static func megaphone_sent() -> Dictionary:
	return { "op": MEGAPHONE_SENT }


static func report(reason: int, target: String, details: String, records: Array) -> Dictionary:
	return { "op": REPORT, "reason": reason, "name": target, "details": details, "records": records }


static func report_result(code: int, limit: int = 0, used: int = 0) -> Dictionary:
	return { "op": REPORT_RESULT, "code": code, "limit": limit, "used": used }


static func report_state(limit: int, used: int, is_open: bool) -> Dictionary:
	return { "op": REPORT_STATE, "limit": limit, "used": used, "open": is_open }


static func command(line: String) -> Dictionary:
	return { "op": COMMAND, "line": line }


static func notice_ticker(text: String) -> Dictionary:
	return { "op": NOTICE_TICKER, "text": text }


static func shutdown() -> Dictionary:
	return { "op": SHUTDOWN }


## A dev-tool request: [param action] (DEV_*) with its [param fields].
static func dev(action: String, fields: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": DEV, "action": action }
	message.merge(fields)
	return message


static func dev_state(admin: bool, settings: Dictionary) -> Dictionary:
	return { "op": DEV_STATE, "admin": admin, "settings": settings }


static func dev_hold(x: float, y: float, vx: float, vy: float, held: bool) -> Dictionary:
	return { "op": DEV_HOLD, "x": x, "y": y, "vx": vx, "vy": vy, "held": held }


static func item_megaphone(
	slot: int,
	item_id: int,
	lines: PackedStringArray,
	links: Array,
	whisper_icon: bool,
) -> Dictionary:
	return {
		"op": MEGAPHONE,
		"slot": slot,
		"item_id": item_id,
		"text": lines[0] if not lines.is_empty() else "",
		"lines": Array(lines),
		"links": links,
		"whisper": whisper_icon,
	}


static func megaphone(slot: int, item_id: int, text: String, whisper_icon: bool) -> Dictionary:
	return { "op": MEGAPHONE, "slot": slot, "item_id": item_id, "text": text, "whisper": whisper_icon }


## An item megaphone's line(s): "lines" of {"text" ("Name : text"), "item" ({"item_id", "data"} or empty)}.
static func item_megaphone_line(double: bool, lines: Array[Dictionary], channel: int, whisper_icon: bool) -> Dictionary:
	return {
		"op": MEGAPHONE_LINE,
		"kind": ServerMegaphones.KIND_ITEM,
		"double": double,
		"lines": lines,
		"channel": channel,
		"whisper": whisper_icon,
	}


static func megaphone_line(kind: int, text: String, channel: int, whisper_icon: bool) -> Dictionary:
	return { "op": MEGAPHONE_LINE, "kind": kind, "text": text, "channel": channel, "whisper": whisper_icon }


## [param show_pet]: the request came from a double-click on the pet, and the reply opens its panel (pets.md "The pet
## panel").
static func character_info_request(character_id: int, show_pet: bool = false) -> Dictionary:
	return { "op": CHARACTER_INFO_REQUEST, "character_id": character_id, "show_pet": show_pet }


## [param citizenship]: the character's citizenship record text ([constant Citizenship.RECORD]);
## [param account_citizen]: whether any character of its account has citizenship; [param pet_info]: the summoned pet
## ({"item_id", "name", "level", "closeness", "fullness", "equip"}; empty without one; ui-windows.md 846).
static func character_info(
	character_id: int,
	character_name: String,
	level: int,
	job: int,
	fame_value: int,
	look: Array,
	items: Array,
	citizenship: String = "",
	account_citizen: bool = false,
	pet_info: Dictionary = { },
) -> Dictionary:
	return {
		"op": CHARACTER_INFO,
		"character_id": character_id,
		"name": character_name,
		"level": level,
		"job": job,
		"fame": fame_value,
		"look": look,
		"items": items,
		"citizenship": citizenship,
		"account_citizen": account_citizen,
		"pet": pet_info,
	}


static func fame(character_id: int, up: bool) -> Dictionary:
	return { "op": FAME, "character_id": character_id, "up": up }


static func fame_result(
	result: int,
	character_name: String = "",
	up: bool = true,
	new_fame: int = 0,
	character_id: int = 0,
) -> Dictionary:
	return {
		"op": FAME_RESULT,
		"result": result,
		"name": character_name,
		"up": up,
		"fame": new_fame,
		"character_id": character_id,
	}


static func maple_chat(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": MAPLE_CHAT, "action": action }
	message.merge(extra)
	return message


static func maple_chat_event(room_id: int, action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": MAPLE_CHAT_EVENT, "room_id": room_id, "action": action }
	message.merge(extra)
	return message


static func trade(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": TRADE, "action": action }
	message.merge(extra)
	return message


static func trade_event(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": TRADE_EVENT, "action": action }
	message.merge(extra)
	return message


static func mail(mail_id: int, action: int) -> Dictionary:
	return { "op": MAIL, "mail_id": mail_id, "action": action }


static func mail_list(mails: Array[Dictionary], append: bool) -> Dictionary:
	return { "op": MAIL_LIST, "mails": mails.duplicate(true), "append": append }


static func mail_result(result: int, mail_id: int, sent_mail: Dictionary = { }) -> Dictionary:
	return { "op": MAIL_RESULT, "result": result, "mail_id": mail_id, "mail": sent_mail.duplicate(true) }


static func mini_room(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": MINI_ROOM, "action": action }
	message.merge(extra)
	return message


static func mini_room_event(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": MINI_ROOM_EVENT, "action": action }
	message.merge(extra)
	return message


static func mini_room_balloon(character_id: int, balloon: Dictionary) -> Dictionary:
	return { "op": MINI_ROOM_BALLOON, "character_id": character_id, "balloon": balloon.duplicate() }


static func player_shop(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": PLAYER_SHOP, "action": action }
	message.merge(extra)
	return message


static func player_shop_event(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": PLAYER_SHOP_EVENT, "action": action }
	message.merge(extra)
	return message


static func buddy_request(action: int, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": BUDDY_REQUEST, "action": action }
	message.merge(extra)
	return message


static func buddy_list(capacity: int, groups: Array, entries: Array, invisible: bool, blacklist: Array) -> Dictionary:
	return {
		"op": BUDDY_LIST,
		"capacity": capacity,
		"groups": groups.duplicate(),
		"entries": entries,
		"invisible": invisible,
		"blacklist": blacklist.duplicate(true),
	}


static func buddy_result(result: int, buddy_name: String = "") -> Dictionary:
	return { "op": BUDDY_RESULT, "result": result, "name": buddy_name }


static func buddy_invite(character_id: int, requester_name: String) -> Dictionary:
	return { "op": BUDDY_INVITE, "character_id": character_id, "name": requester_name }


static func buddy_login(buddy_name: String) -> Dictionary:
	return { "op": BUDDY_LOGIN, "name": buddy_name }


static func buddy_location(character_id: int, kind: int, map_id: int = 0, channel_name: String = "") -> Dictionary:
	return {
		"op": BUDDY_LOCATION,
		"character_id": character_id,
		"kind": kind,
		"map_id": map_id,
		"channel_name": channel_name,
	}


static func group_chat(kind: int, recipients: Array, text: String) -> Dictionary:
	return { "op": GROUP_CHAT, "kind": kind, "recipients": recipients, "text": text }


static func group_chat_line(kind: int, character_id: int, sender_name: String, text: String) -> Dictionary:
	return { "op": GROUP_CHAT_LINE, "kind": kind, "character_id": character_id, "name": sender_name, "text": text }


static func party_hp(character_id: int, hp: int, max_hp: int) -> Dictionary:
	return { "op": PARTY_HP, "character_id": character_id, "hp": hp, "max_hp": max_hp }


static func emotion(expression: int, duration_ms: int) -> Dictionary:
	return { "op": EMOTION, "expression": expression, "duration_ms": duration_ms }


static func user_emotion(character_id: int, expression: int, duration_ms: int) -> Dictionary:
	return { "op": USER_EMOTION, "character_id": character_id, "expression": expression, "duration_ms": duration_ms }


static func user_chair(character_id: int, seat_id: int, chair_id: int) -> Dictionary:
	return { "op": USER_CHAIR, "character_id": character_id, "seat_id": seat_id, "chair_id": chair_id }


## [param look]: [category, item id] pairs (body, head, face, hair, then the worn items).
## [param rings]: the worn Chat / Label Rings' styles ([method ServerCharacter.get_ring_values]).
static func user_look(character_id: int, look: Array, rings: Dictionary = { }) -> Dictionary:
	return { "op": USER_LOOK, "character_id": character_id, "look": look, "rings": rings }


## A controlled mob's move: the action it carries (-1 for none), the skill entry it used (0 for none), whether
## it wants to attack next, and where it is.
static func mob_move(
	mob_id: int,
	action: int,
	skill_id: int,
	wants_attack: bool,
	x: int,
	y: int,
	foothold_id: int,
	path: Array = [],
) -> Dictionary:
	return {
		"op": MOB_MOVE,
		"id": mob_id,
		"action": action,
		"skill_id": skill_id,
		"wants_attack": wants_attack,
		"x": x,
		"y": y,
		"foothold_id": foothold_id,
		"path": path,
	}


## A controlled mob's move relayed to another client: the action it carries and the path's elements
## ([method MovePath.Element.to_array]).
static func mob_moved(mob_id: int, action: int, path: Array) -> Dictionary:
	return { "op": MOB_MOVED, "id": mob_id, "action": action, "path": path }


## An attack: [param targets] holds one entry per mob, {"id", "damage": Array[int] (one per line), "delays":
## Array[int] (ms after the attack starts)}; [param skill_id] at [param skill_level] (0 for none).
## An attack; a shot also names its ammunition, [param bullet] = [Use-tab slot, item id, count] (empty for none).
## [param soul_arrow]: the Soul Arrow skill a shot flew under (0 for none; items.md "Ammo" 5).
static func attack(
	op: int,
	skill_id: int,
	skill_level: int,
	targets: Array,
	bullet: Array = [],
	soul_arrow: int = 0,
) -> Dictionary:
	return {
		"op": op,
		"skill_id": skill_id,
		"skill_level": skill_level,
		"targets": targets,
		"bullet": bullet,
		"soul_arrow": soul_arrow,
	}


static func chat(text: String) -> Dictionary:
	return { "op": CHAT, "text": text, "flags": CHAT_LOG | CHAT_BALLOON }


## [param name] (character [param character_id]) said [param text] on the map.
static func user_chat(character_id: int, name: String, admin: bool, text: String, flags: int) -> Dictionary:
	return { "op": USER_CHAT, "character_id": character_id, "name": name, "admin": admin, "text": text, "flags": flags }


## [param result]: [constant HIT_RESULT_HIT], [constant HIT_RESULT_MISS] (avoided) or [constant HIT_RESULT_GUARD]
## (damage 0 for the last two).
## [param mob_id] / [param attack_index]: the mob object and its attack index (−1 for a touch), so the server can apply
## the attack's disease (buffs.md 9).
## [param reflect]: Invincible's reflected damage on the touching mob (combat.md 47; 0 without it).
static func user_hit(
	damage: int,
	result: int = HIT_RESULT_HIT,
	mob_id: int = 0,
	attack_index: int = -1,
	reflect: int = 0,
) -> Dictionary:
	return {
		"op": USER_HIT,
		"damage": damage,
		"result": result,
		"mob_id": mob_id,
		"attack": attack_index,
		"reflect": reflect,
	}


## Moves the item in [param tab] slot [param source] to [param destination] (0 drops [param count] of it where the
## character stands at ([param x], [param y]); −1 moves the whole stack).
static func item_move(tab: int, source: int, destination: int, count: int, x: int = 0, y: int = 0) -> Dictionary:
	return { "op": ITEM_MOVE, "tab": tab, "source": source, "destination": destination, "count": count, "x": x, "y": y }


static func meso_drop(amount: int, x: int, y: int) -> Dictionary:
	return { "op": MESO_DROP, "amount": amount, "x": x, "y": y }


static func drop_pickup(drop_id: int, x: int, y: int) -> Dictionary:
	return { "op": DROP_PICKUP, "id": drop_id, "x": x, "y": y }


## [param party_mask]: a party skill's members in reach (skills.md 19: 0x80 without a party, else slots 0-5 as bits
## 5..0, the caster always set); 0 for other skills.
static func skill_use(skill_id: int, skill_level: int, x: int, y: int, party_mask: int = 0) -> Dictionary:
	return {
		"op": SKILL_USE,
		"skill_id": skill_id,
		"skill_level": skill_level,
		"x": x,
		"y": y,
		"party_mask": party_mask,
	}


static func skill_cancel(skill_id: int) -> Dictionary:
	return { "op": SKILL_CANCEL, "skill_id": skill_id }


static func buff_expired() -> Dictionary:
	return { "op": BUFF_EXPIRED }


## Temporary stats set: [param regular] stat → [n, reason, duration ms (−1 for none)], [param indie] stat →
## {reason → [value, elapsed ms, duration ms]}, [param extras] regular stat → extra value (Dark Sight's speed
## penalty).
static func temporary_stat_set(regular: Dictionary, indie: Dictionary, extras: Dictionary = { }) -> Dictionary:
	return { "op": TEMPORARY_STAT_SET, "regular": regular, "indie": indie, "extras": extras }


## Temporary stats reset: stat → the reasons removed.
static func temporary_stat_reset(stats: Dictionary) -> Dictionary:
	return { "op": TEMPORARY_STAT_RESET, "stats": stats }


## Mob [param mob_id]'s stats set: as [method temporary_stat_set] (durations in ms).
## [param dots]: the DoT entries set ({"caster_id", "skill_id", "damage", "interval_ms", "ticks"}; buffs.md 26).
static func mob_stat_set(
	mob_id: int,
	regular: Dictionary,
	indie: Dictionary,
	extras: Dictionary = { },
	dots: Array = [],
) -> Dictionary:
	return { "op": MOB_STAT_SET, "id": mob_id, "regular": regular, "indie": indie, "extras": extras, "dots": dots }


## Mob [param mob_id]'s stats reset: stat → the reasons removed.
## [param dots]: the DoTs that ended early, as [caster id, skill id] pairs.
static func mob_stat_reset(mob_id: int, stats: Dictionary, dots: Array = []) -> Dictionary:
	return { "op": MOB_STAT_RESET, "id": mob_id, "stats": stats, "dots": dots }


static func npc_talk(npc_id: int, x: int, y: int) -> Dictionary:
	return { "op": NPC_TALK, "npc_id": npc_id, "x": x, "y": y }


## A script dialog of [param type] ([NpcScript] constants) from [param npc_id]: [param text] and [param extra]
## (Say: prev / next; AskNumber: default / min / max; AskText: default / min / max; param bits as "param").
static func npc_dialog(npc_id: int, type: int, text: String, extra: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": NPC_DIALOG, "npc_id": npc_id, "type": type, "text": text }
	message.merge(extra)
	return message


## Field effect [param subtype] with its [param fields] (summon: n, x, y; tremble: heavy, delay_ms; object show /
## hide: name (and prefix); screen: path; sound: name, volume, delay_ms).
static func field_effect(subtype: int, fields: Dictionary = { }) -> Dictionary:
	var message: Dictionary = { "op": FIELD_EFFECT, "subtype": subtype }
	message.merge(fields)
	return message


static func npc_dialog_reply(type: int, answer: Variant) -> Dictionary:
	return { "op": NPC_DIALOG_REPLY, "type": type, "answer": answer }


static func quest_clear_effect() -> Dictionary:
	return { "op": USER_EFFECT, "type": USER_EFFECT_QUEST_CLEAR }


static func user_effect_affected(skill_id: int) -> Dictionary:
	return { "op": USER_EFFECT, "type": USER_EFFECT_AFFECTED, "skill_id": skill_id }


static func user_effect_heal(amount: int) -> Dictionary:
	return { "op": USER_EFFECT, "type": USER_EFFECT_HEAL, "amount": amount }


static func skill_cooldown(skill_id: int, duration_ms: int) -> Dictionary:
	return { "op": SKILL_COOLDOWN, "skill_id": skill_id, "duration_ms": duration_ms }
