## A playable map: shows a map's scene ([MapScene]), builds its collision space from the scene's rules and ticks
## everything on it. It is the client's side of the game: the server ([GameServer], in-process for now) spawns
## the mobs and drops and keeps the character's stats and items, telling the field through [Packet] messages.
## Portals lead to other maps: the screen fades to black (the field frozen), the next map loads around the
## character and fades back in (v83: CField::Close 0x63988A fades out, CField::Init 0x529269 fades in).
##
## Draw order: the map scene (backgrounds, layers 0-7 each with the characters/mobs/NPCs standing in it, the
## visible portals, foregrounds), then chat balloons and damage numbers.
class_name Field
extends Node2D

## Map [param id] has loaded and the character stands in it (also after a channel change).
signal map_loaded(id: int)
## The character's stats [param keys] changed (all of them when the server sends the whole character).
signal stats_changed(keys: Array)

## A map change fades out to black over this long with the field frozen, and the next map fades in over as long
## (CW: decomp/spec/map-rendering.md 20-21; the fade-in is shortened by how light the screen already is, which
## after the black fade-out is not at all).
## How often record updates held back outside towns are applied (quests.md 6).
## The Truth Booth's field type (field.md "Field types": no moving, jumping, attacking, skills, portals or pickups).
const TRUTH_BOOTH_FIELD_TYPE: int = 218
const RECORD_FLUSH_MS: int = 1000
const FADE_OUT_MS: float = 300.0
const FADE_IN_MS: float = 300.0
## The first map after the login screen fades in faster (login-screens.md "Entering the game": ~150 ms).
const LOGIN_FADE_IN_MS: float = 150.0
## The Up key does nothing this long after entering a map, nor within [constant EXCLUSIVE_GAP_MS] of the last
## exclusive request (a transfer); a reserved transfer goes out at the movement flush only
## [constant RESERVED_TRANSFER_GAP_MS] after the last one (field.md Entering 6, Portals 2 and 4).
const ENTER_GRACE_MS: int = 750
const EXCLUSIVE_GAP_MS: int = 500
const RESERVED_TRANSFER_GAP_MS: int = 200
## Transfer refusals (field.md "Portals and map transfer" 10).
const PORTAL_CLOSED: String = "The portal is closed for now."
const CANNOT_GO_THERE: String = "You cannot go to that place."
const CANNOT_TELEPORT: String = "You cannot teleport from here."
## Channel change messages (login-and-channels.md "Channel change" 3, 5). Assumed until traced: they go to the chat
## log as system lines, and the generic refusal's wording.
const IN_BATTLE: String = "You can't do that during battle. Please try again in %d sec."
const CANNOT_ON_MAP: String = "You cannot do that on this map."
const CANNOT_CHANGE_CHANNEL: String = "You cannot move to the requested channel."
## The channel change's exclusive gate: 500 ms since the last reply.
const CHANNEL_GATE_MS: int = 500
## The disease chat lines (StringPool 2062, 2070, 2063, 2065, 2069, 2071; Slow has none).
const DISEASE_LINES: Dictionary[int, String] = {
	TemporaryStats.SEAL: "You skill has been sealed up, making you unable to use it.",
	TemporaryStats.DARKNESS: "You have been cursed, so your attack misses.",
	TemporaryStats.WEAKNESS: "You've been weakened, making you unable to jump.",
	TemporaryStats.STUN: "You've been stunned and are temporarily unable to move.",
	TemporaryStats.CURSE: "You've been cursed, so the amount of EXP you'll receive will decrease.",
	TemporaryStats.POISON: "You have been poisoned, so your HP will slowly decrease.",
}
## Reactor hits (field.md "Reactors"): a skill reaches a reactor whose box widened by this holds the character, and
## lands this long after; footholds shorter than this don't place reactors.
const SKILL_REACH := Vector2i(60, 10)
const SKILL_HIT_DELAY_MS: int = 800
const MIN_REACTOR_FOOTHOLD: float = 8.0
## StringPool 2801.
const QUEST_ARRIVED: String = "A quest has arrived! Please click the light bulb icon on your screen."
## The character arrives this far above its portal and drops onto the ground below (CUserLocal 0x949513).
const SPAWN_RAISE: int = 10
## A direct cosmetic coupon's question (SP 1126).
const COSMETIC_QUESTION: String = "Would you like to use #b%s#k?"
## Chat balloon style NPCs speak in (0x6D271F).
const NPC_BALLOON_STYLE: String = "npc"
## How near the local character must be to hear an NPC's citizen lines (npcs.md 5).
const CITIZEN_LINE_RANGE: float = 200.0
## Talking (npcs.md "Talking" 1-2; a single click talks in CW, live): the click reach (√(1166² + 966²)), the NPC
## Chat key's reach, and the throttles.
const NPC_CLICK_RANGE: int = 1514
const NPC_KEY_RANGE: float = 200.0
## A click talks at most this often; the NPC Chat key at most every [constant NPC_KEY_GAP_MS].
const NPC_CLICK_GAP_MS: int = 200
const NPC_KEY_GAP_MS: int = 500
## Chat balloon style users speak in: their balloon id's, "0" for a new character (decomp/spec/social.md); the dead
## speak in "dead".
const DEAD_BALLOON_STYLE: String = "dead"
## Another player's balloon (their Chat Ring isn't known yet: the plain style).
const DEFAULT_BALLOON_STYLE: String = "0"
## A meso drop needs a foothold this far above the character's feet or lower.
const MESO_DROP_FLOOR_RISE: int = 10
## The summoned mobs' appear effects (Effect/Summon.img).
const SUMMON_EFFECT: String = "Summon"
## Quest gain lines (SP 223 / 228 mesos, 221 / 222 fame, 234 / 237 items, 26-29 tab names).
const MESO_GAINED: String = "You have gained mesos (+%d)"
const MESO_LOST: String = "You have lost mesos (%d)"
const FAME_GAINED: String = "You have gained fame. (+%d)"
const FAME_LOST: String = "You have lost fame (%d)"
const ITEM_EARNED: String = "%s x%d earned. (%s)"
const ITEM_LOST: String = "%s x%d has been lost. (%s)"
const TAB_NAMES: Dictionary = {
	ItemData.Tab.EQUIP: "Equip",
	ItemData.Tab.USE: "Use",
	ItemData.Tab.SETUP: "Setup",
	ItemData.Tab.ETC: "Etc",
	ItemData.Tab.DECO: "Dec.",
	ItemData.Tab.CASH: "Cash",
}
## Effect/Quest.img: the quest effect art (user effect 8's effect form).
const QUEST_EFFECT: String = "quest"
## The field effect screens (Map/Effect.img).
const MAP_EFFECT: String = "map_effect"
## Death (decomp/spec/field.md "Death and revive"; death.md): the texts (StringPool, chat log), how long a revive
## request blocks a new dialog, and the Safety Charm.
const CANT_PICK_UP_DEAD: String = "You can't pick up that item while you are incapacitated."
## The reset scrolls' texts (items.md "Special consumables" 3): SP 2207, 3592, 3591, the questions 3583 / 3582, the
## results 3587 / 3588 (AP) and 3585 / 3586 (SP).
const AP_RESET_LEVEL_LOW: String = "Your level is too low to use the selected item."
const AP_RESET_NOTHING: String = "The scroll cannot be used because\nyou don't have any AP that can be reset."
const SP_RESET_NOTHING: String = "Unable to use scroll.\nYou have no SP to reset."
const AP_RESET_ASK: String = "Do you wish to use the AP Reset Scroll to\nreset all of your AP?\n(Your default 4 AP will not be reset.)"
const SP_RESET_ASK: String = "Would you like to use the SP Reset Scroll\nto reset all your SP?\n(Beginner skills will not be reset.)"
const AP_RESET_DONE: String = "You've used the AP Reset Scroll to\nreset all of your AP."
const AP_RESET_FAILED: String = "Failed to use AP Reset Scroll."
const SP_RESET_DONE: String = "The SP Reset Scroll has reset your SP!"
const SP_RESET_FAILED: String = "SP Reset Scroll failed."
## Portable Storage's request gap, SP 3999 and SP 132.
const PORTABLE_STORAGE_GAP_MS: int = 500
const PORTABLE_STORAGE_COOLING: String = "Currently on Cooldown. You can use it again after %s."
const BUSY_ELSEWHERE: String = "You cannot do that while doing something else."
const LOGIN_STAGE: String = "res://login/login_stage.tscn"
## The Logout question (login-and-channels.md "Logout to character select").
const LOGOUT_QUESTION: String = "Are you sure you want to logout?"
## SP 6052: the system menu's Quit.
const QUIT_QUESTION: String = "Are you sure you want to quit?"
## SP 6262 / 6263 (live 2026-10-25_17-50-00 / 17-50-23).
const PORTABLE_STORAGE_ASK: String = (
	"Once used, Portable Storage cannot be\nused again for 1 hour.\n"
	+ "Are you sure you want to use the\nPortable Storage?"
)
const PORTABLE_STORAGE_CLOSE: String = (
	"Once closed, Portable Storage cannot be\nused again until the cooldown has\n"
	+ "passed.\nAre you sure you want to close it?"
)
## An effect item turns on or off at most 2000 ms after the last turn-on.
const EFFECT_ITEM_GAP_MS: int = 2000
## SP 180 and SP 1114 (field.md "Weather" 1).
const WEATHER_RUNNING: String = "The effect is taking place right now.\nPlease try it later."
const WEATHER_PROMPT: String = "Please enter the attached message"
## The reset scrolls' request gaps.
const AP_RESET_GAP_MS: int = 500
const SP_RESET_GAP_MS: int = 200
## SP 4874: a weather template without the sender's text.
const WEATHER_CONFIRM: String = "Are you sure you want to use it?"
const EXP_LOST: String = "You have lost %d EXP for dying"
const EXP_LOST_HINT: String = (
	"You have died and lost EXP. You can purchase a Safety Charm from the Cash Shop to prevent EXP loss upon death."
)
const CHARM_SAVED: String = "The EXP did not drop after using %s item."
## Scroll result lines by result code: [named (both ids known), id-less] (SP 438 / 437, 440 / 439, 442 / 441,
## 3540 / 3539; items.md "Scrolling" 5).
const SCROLL_LINES: Dictionary = {
	Scrolls.Result.SUCCEEDED: [
		"The %s lights up, and its mysterious energies transfer to %s.",
		"The scroll lights up, and then its mysterious power has been transferred to the item.",
	],
	Scrolls.Result.FAILED: [
		"The %s lights up, but nothing happens to %s.",
		"The scroll lights up, but the item winds up as if nothing happened.",
	],
	Scrolls.Result.DESTROYED: [
		"The power of %s has destroyed %s.",
		"The item is destroyed due to the overwhelming power of the scroll.",
	],
	Scrolls.Result.CANNOT_USE: ["In %s, you cannot use %s.", "Cannot be used on this item."],
}
## The client asks the server about expired buffs at most this often, for stats this close to their end
## (decomp/spec/buffs.md 12).
const BUFF_EXPIRED_GAP_MS: int = 200
const BUFF_EXPIRED_MARGIN_MS: int = 100
const SAFETY_CHARM_NAME: String = "Safety Charm"
const REVIVE_PENDING_MS: int = 2000
## Map chat logs as "name : text" (decomp/spec/social.md "Receiving map chat").
const CHAT_LINE: String = "%s : %s"
## The pickup box around the character's feet: x ± 25, y − 50 .. + 10 (CDropPool::TryPickUpDrop 0x1417FFA30).
const PICKUP_BOX := Rect2i(-25, -50, 50, 60)
## A drop is asked for again only this long after the last request for it, and requests are this far apart.
const PICKUP_RETRY_MS: int = 3000
const PICKUP_GAP_MS: int = 30
## System message texts (StringPool 191, 223, 234, 240, 2118).
const EXP_MESSAGE: String = "You received EXP (+%d)"
## A field sound's volume: 100 is full, at most 128 (field.md "Field effects" 1).
const FIELD_SOUND_FULL: int = 100
const FIELD_SOUND_MAX: int = 128
## Character info by double-click (assumed half width of the click box), and the fame lines (StringPool 248-259).
const CHARACTER_CLICK_HALF_WIDTH: float = 20.0
## A contribution gain (SP 6061).
const CONTRIBUTION_LINE: String = "You have gained %s Contribution (+%d)"
## The user menu's Friend on a buddy (SP 1016).
const ALREADY_BUDDY: String = "That character is already registered as your buddy."
const DOUBLE_CLICK_MS: int = 500
const FAME_RAISED: String = "You have raised '%s''s level of fame."
const FAME_DROPPED: String = "You have dropped '%s''s level of fame."
const FAME_BAD_NAME: String = "The user name is incorrectly entered."
const FAME_LOW_LEVEL: String = "Users under level %d are unable to raise or lower fame."
const FAME_TODAY: String = "You can't raise or drop a level of fame anymore for today."
const FAME_THIS_MONTH: String = "You can't raise or drop a level of fame of that character anymore for this month."
const FAME_WAS_RAISED: String = "'%s' has raised '%s''s level of fame."
const FAME_WAS_DROPPED: String = "'%s' has dropped '%s''s level of fame."
const FAME_ERROR: String = "The level of fame has neither been raised or dropped due to an unexpected error."
## The chat input's buddy, group and party targets.
const BUDDY_TARGET: int = 1
const GROUP_TARGET: int = 2
const PARTY_TARGET: int = 3
## The party bonus line (SP 2624, exp.md 4).
const PARTY_EXP_MESSAGE: String = "Bonus EXP for PARTY (+%d)"
## The SP gained message (decomp/spec/exp.md 16: CW always uses this text).
const SP_MESSAGE: String = "You have earned some Level (%d) Job Advancement SP! (+%d)"
const MESO_MESSAGE: String = "You have gained mesos (+%d)"
const ITEM_MESSAGE: String = "%s x%d earned."
const INVENTORY_FULL_MESSAGE: String = "You can't get anymore items."
## Quest result notices (13, 15, 16, 18, 19, 26).
const QUEST_RESULT_TEXTS: Dictionary[int, String] = {
	13: "The quest has ended\r\ndue to an unknown error.",
	15: "You don't have enough Mesos.",
	16: "You've reached your meso cap. Try again.",
	18: "Unable to retrieve it due to the equipment\r\n currently being worn by the character.",
	19: "You may not possess more than \r\none of this item.",
	26: "Item cannot be obtained when incapacitated.",
}
const UNAVAILABLE_MESSAGE: String = "This item is unavailable for pick-up."
## A meso pickup refused at the meso cap (pickup result 5, SP 4791; drops.md 25).
const MESO_CAP_MESSAGE: String = "You can't pick up the mesos, because you've already reached your maximum amount."
## Quest results 14 and 20 (SP 2231, 2232, 3076, 2812).
const QUEST_INVENTORY_FULL: String = "%s item inventory is full."
const QUEST_OR: String = " or "
const QUEST_MONEY_OR: String = "Either you don't have enough Mesos or %s"
const QUEST_EXPIRED: String = "The [%s] quest expired because the time limit ended"

## Folder the converted assets load from (empty keeps the current one), and which client's rules apply (where
## the clients differ); both are set on ready.
@export_dir var asset_root: String = ""
@export var client_rules: ClientRules.Client = ClientRules.Client.CLASSIC_WORLD
## Map to load on ready (0 to load manually with [method load_map]).
@export var map_id: int = 0
## Name of the portal the player appears at.
@export var spawn_portal: String = "sp"
@export var show_debug: bool = true
## The first map fades in from black (entering from the login screen).
@export var fade_in_on_start: bool = false
## Weapon the player holds (0 for none).
@export var player_weapon: int = 0
## Debug: a full stack of these arrows or throwing stars starts in the Use tab (an item id; 0 for none). Shots take
## their ammunition from the Use tab like any other.
@export var player_bullet: int = 0
## Debug: skills bound to keys (key → skill id) on top of the character's key map, the first time it arrives.
@export var player_skill_keys: Dictionary[Key, int] = { }
## The player's level, job and ability points (a new beginner when not set), kept across map changes.
@export var player_stats: CharacterStats
## The character's items as the server last reported them (tab → slot → [item id, count]), kept from map to map.
var inventory: Dictionary[int, Dictionary] = { }
## The character's quests: records, the NPCs' quest lists and icons.
var quests := ClientQuests.new()
## The map's background music, kept playing across maps that use the same track.
## The background music (crossfades; audio.md "BGM").
var bgm := Bgm.new()
## The local character's name tag.
var _player_tag: NameTag
## The map's time-of-day clock, null on maps without one.
var _map_clock: MapClock
## The map's ship, null on maps without one.
var _ship: ShipView
## Runs the client-local quest dialogs.
var quest_dialogs := QuestDialogs.new()
## Skills on their server cooldown (skill id → [end (Time.get_ticks_msec), length ms]), kept from map to map.
var skill_cooldowns: Dictionary[int, Array] = { }
## When the last "a buff has expired" request went out (field ms).
var _buff_expired_asked_ms: int = -BUFF_EXPIRED_GAP_MS
## Whether [member player_skill_keys] were bound already.
var _debug_keys_sent: bool = false
## The HP / MP regeneration requests' timers (a new map starts them over).
var regen := RegenRequests.new()
## The tombstone on the dead character, and until when a revive request blocks a new death dialog.
var tombstone: Tombstone
## The map's hidden portals (pt 10 / 11), revealed near the character.
var _hidden_portals: Array[MapPortal] = []
## The map's objects that hurt on contact.
var _obstacles: Array[MapObject] = []
## Quest record updates held back outside towns (quests.md 6), and when they were last applied.
var _deferred_records: Array[Dictionary] = []
var _records_flushed_ms: int = 0
var _revive_pending_until_ms: int = 0
## Mobs the server spawns next to the player when the map loads, for testing.
@export var extra_mobs: Array[int] = []

## The map shown, and its rules.
var map: MapScene
var data: MapData
var space: PhysicalSpace
var player: Player
var mobs: Array[Mob] = []
## The drops on the map, by id, in the order they appeared.
var drops: Dictionary[int, DropView] = { }
## Drops that left the field but still play their pickup flight or fade (they free themselves when done).
var _leaving_drops: Array[DropView] = []
## The map's reactors by object id.
var reactors: Dictionary[int, ReactorView] = { }
## The connection to the server (in this process unless [member server_address] names one).
var connection: ServerConnection
## Hands each server message to its handlers ([method _register_handlers]).
var router := MessageRouter.new()
## A server to join over the network ("host:port"; empty: the in-process server). Set before the first map loads.
static var server_address: String = ""
## The world the character plays in, its channels as the login's world list said (the channel window shows only
## these) and the channel it's on (0-based).
var world_id: int = 0
var world_name: String = ""
var world_channels: Array = []
var channel: int = 0
## The status bar and side messages, kept across map changes.
var hud := Hud.new()
## Time of the current tick, in ms since the field started.
var time_ms: int = 0
var npcs: Array[Npc] = []
## The character's party: its data, requests, results, invites and party chat.
var party_client: PartyClient
## The character's whispers: the partner, the history, sending and receiving.
var whisper_client: WhisperClient
## The character's buddy list and blacklist.
var buddy_client: BuddyClient
## MapleChat: the room, its window and invites.
var maple_chat_client: MapleChatClient
## Trade: the room, its window and invites.
var trade_client: TradeClient
var report_client: ReportClient
## The admin dev tools (F8; [DevToolsClient]).
var dev_tools: DevToolsClient
## The Mailbox's mail and window.
var mail_client: MailClient
## Crafting (the Crafting Journal and the craft in progress).
var crafting_client: CraftingClient
## The Beauty Album.
var beauty_album_client: BeautyAlbumClient
## Housing (the house you're in, its furniture, Visit Neighbors, edit mode).
var housing_client: HousingClient
var pet_client: PetClient
var cash_shop_client: CashShopClient
## Omok and Match Cards rooms.
var mini_room_client: MiniRoomClient
## Player shops.
var player_shop_client: PlayerShopClient
## The open citizenship contract, if any.
var _contract: CitizenshipContractWindow
## The room balloons over owners, by character id.
var _room_balloons: Dictionary[int, RoomBalloon] = { }
## The fame buttons' block (after a fame or "today"; lifted by a stage change) and the last character click.
var _fame_blocked: bool = false
var _character_click_id: int = 0
var _character_click_ms: int = 0
## Party members' HP from the server, by character id: [hp, max hp] (the overhead bars).
var _party_hp: Dictionary[int, Array] = { }
## The other players in the map, by character id.
var remote_characters: Dictionary[int, RemoteCharacter] = { }
## When a click / the NPC Chat key last talked to an NPC (field ms).
var _npc_click_ms: int = -NPC_CLICK_GAP_MS
var _npc_key_ms: int = -NPC_KEY_GAP_MS
var camera: FieldCamera
## Chat balloons show above the map (Gr2D z 0xC00613DC), damage numbers above everything else.
var chat_balloon_layer: Node2D
## The balloon over the local character, replaced by its next line.
var player_balloon: ChatBalloon
var damage_number_layer: Node2D
## Effects with no owner, at absolute z 398500 (map-rendering.md 13b).
var free_effect_layer: Node2D
## The map's portals.
var portals: PortalList

## Everything built for the current map, replaced on a map change.
var _content: Node2D
var _screen_fade := ScreenFade.new()
## True when the fade lives in the window's UI layers (over the HUD) rather than in the field's view.
var _fade_in_window: bool = false
## A map change in progress: where it leads, and how far the fade out / in has come (negative when not
## fading).
var _transfer_map_id: int = 0
var _transfer_portal_name: String = ""
## A position the next map's character appears at instead of its portal (a channel change's chase x / y), or null.
var _transfer_chase: Variant = null
var _fade_out_ms: float = -1.0
## Set while a map change loads the next map: the messages still waiting are handled, not dropped.
var _changed_map: bool = false
var _fade_in_ms: float = -1.0
## How long the running fade-in lasts.
var _fade_in_length_ms: float = FADE_IN_MS
## When the current map was entered.
var _entered_ms: int = 0
## SP 2972: an item megaphone's message with its item's name.
## An item megaphone's linked item, drawn faux-bold in the chat log.
const ITEM_SPAN: String = "[%s]"
const ITEM_MEGAPHONE_GAP_MS: int = 500
## The open Item Megaphone dialog, if any.
var _item_megaphone: ItemMegaphoneDialog
## When the last effect item was turned on (Time.get_ticks_msec).
var _effect_item_on_ms: int = -EFFECT_ITEM_GAP_MS
## A portal the Up key reserved: its transfer goes out at the next movement flush if the character still stands
## on it.
var _reserved_portal: PortalData
## The character's look, kept across map changes.
var _player_look: Array = []
## The mobs on the map by their object id, and the killed ones still playing their death.
var _mobs_by_id: Dictionary[int, Mob] = { }
var _dying_mobs: Dictionary[int, Mob] = { }
## Revived mobs waiting for their parent's death to end, by the parent's object id.
var _revive_waiting: Dictionary[int, Array] = { }
## Summoned mobs waiting: [mob, the effect (null once started), field time the effect starts, time the mob appears].
var _summon_waiting: Array[Array] = []
## When each drop may be asked for again.
var _pickup_retry_ms: Dictionary[int, int] = { }


func _ready() -> void:
	if not asset_root.is_empty():
		Assets.root = asset_root
	ClientRules.client = client_rules
	quests.quest_completable.connect(_on_quest_completable)
	bgm.name = "Bgm"
	add_child(bgm)
	var options := GameOptions.get_options()
	options.applied.connect(bgm.refresh_volume)
	# The saved display options (a resolution saved from the Options window wins over the project settings; the
	# UI Size) take effect; CW only: the v83 comparisons keep their 800x600.
	if Assets.get_client_name(Assets.root) == "cw":
		options.apply_display.call_deferred()
	# Distance volume is measured from the local character (audio.md 9).
	Sfx.get_listener = func() -> Variant:
		if is_instance_valid(player):
			return player.position
		return null
	_set_up_quest_dialogs()
	var scaler: ScreenScalerNode = ScreenScalerNode.of(self)
	# The fade covers the whole window, the UI included (above the HUD, below the cursor).
	_fade_in_window = scaler != null and scaler.add_ui(_screen_fade)
	if not _fade_in_window:
		add_child(_screen_fade)
	if scaler != null:
		scaler.resolution_changed.connect(_on_resolution_changed)
	if map_id != 0:
		load_map(map_id)
		# From the login screen the first map fades in from black, like a map change; Game/GameIn (audio.md 6) has
		# played already, when the server accepted the character. A debug scene that starts in a map plays it here.
		if not fade_in_on_start:
			Sfx.play(self, "Game/GameIn")
		else:
			_screen_fade.set_brightness(0)
			_fade_in_ms = 0.0
			_fade_in_length_ms = LOGIN_FADE_IN_MS
	GameClock.ticked.connect(_on_tick)
	_add_hud()
	var presence: DiscordPresenceNode = DiscordPresenceNode.of(self)
	if presence != null:
		presence.watch_field(self)


## Cleans up when the field is deleted, not when it leaves the tree: the ScreenScaler moves the main scene into its
## world view, which would otherwise free the HUD it already holds and drop the connection.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	GameCursor.world_hover = func(_at: Vector2) -> bool:
		return false
	# The distance volume stops following this field's character.
	Sfx.get_listener = Callable()
	if is_instance_valid(hud) and hud.get_parent() != self:
		hud.queue_free()
	if is_instance_valid(_screen_fade) and _screen_fade.get_parent() != self:
		_screen_fade.queue_free()
	if connection != null:
		connection.close()
		connection = null


func _process(delta: float) -> void:
	if mini_room_client != null:
		mini_room_client.tick()
	if dev_tools != null:
		dev_tools.process(int(delta * 1000.0))
	if _fade_out_ms >= 0.0:
		_fade_out_ms += delta * 1000.0
		# The client recomputes the brightness from the elapsed time before each frame it draws.
		var left_ms: float = FADE_OUT_MS - minf(_fade_out_ms, FADE_OUT_MS)
		_screen_fade.set_brightness(int(ScreenFade.MAX_BRIGHTNESS * left_ms / FADE_OUT_MS))
		if _fade_out_ms >= FADE_OUT_MS:
			_fade_out_ms = -1.0
			_screen_fade.set_brightness(0)
			_change_map()
	elif _fade_in_ms >= 0.0:
		_fade_in_ms += delta * 1000.0
		_screen_fade.set_brightness(
			int(ScreenFade.MAX_BRIGHTNESS * minf(_fade_in_ms, _fade_in_length_ms) / _fade_in_length_ms)
		)
		if _fade_in_ms >= _fade_in_length_ms:
			_fade_in_ms = -1.0
			_fade_in_length_ms = FADE_IN_MS


func _unhandled_input(event: InputEvent) -> void:
	# F8: the admin dev tools; with them, Mouse 4 (the mob vacuum) and the player pickup's clicks.
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F8 and dev_tools != null:
		dev_tools.toggle()
		get_viewport().set_input_as_handled()
		return
	if dev_tools != null and event is InputEventMouse:
		# The cursor in map coordinates (the field's own: the viewport's scaling taken out).
		dev_tools.cursor = (make_input_local(event) as InputEventMouse).position
		if event is InputEventMouseButton and dev_tools.handle_input(event):
			get_viewport().set_input_as_handled()
			return
	# The house edit mode takes the map's mouse and keys (housing.md 15-17).
	if (
		housing_client != null and housing_client.editor != null and housing_client.editor.active
		and (event is InputEventMouse or event is InputEventKey)
	):
		var local: InputEvent = make_input_local(event)
		var map_at: Vector2 = (local as InputEventMouse).position if local is InputEventMouse else Vector2.ZERO
		if housing_client.editor.handle_input(event, map_at):
			get_viewport().set_input_as_handled()
			return
	var click := event as InputEventMouseButton
	# A left release on an NPC talks (the press doesn't count). The event is in the world view's pixels already
	# (not the window's): it only needs the camera undone.
	# An open shop or storage locks the field's clicks (ui-drawing.md "Shop behavior").
	if click != null and hud.is_trade_window_open():
		return
	if (
		click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and connection != null
		and _click_room_balloon((make_input_local(click) as InputEventMouseButton).position)
	):
		get_viewport().set_input_as_handled()
		return
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and connection != null:
		_check_character_double_click((make_input_local(click) as InputEventMouseButton).position)
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT and connection != null:
		_open_user_menu((make_input_local(click) as InputEventMouseButton).position)
	if click != null and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var at: Vector2 = (make_input_local(click) as InputEventMouseButton).position
		# The head bulb opens its quest menu (quests.md 14a).
		if player != null and player.get_quest_bulb_rect().has_point(at) and not hud.is_npc_dialog_open():
			quest_dialogs.talk_self()
			return
		if housing_client != null and housing_client.click(at):
			return
		var npc: Npc = _npc_at(at)
		if npc != null:
			_click_npc(npc)
	# The debug overlay key only works in debug builds and only while no key binding uses it (F3 is a face key
	# by default), like ScreenScaler's resolution key.
	if OS.is_debug_build() and event.is_action_pressed(&"toggle_debug") and not _is_key_bound(event):
		set_physics_overlay(not show_debug)


## Whether the HUD's key bindings use [param event]'s key.
func _is_key_bound(event: InputEvent) -> bool:
	return event is InputEventKey and hud != null and hud.key_router.is_key_bound(event as InputEventKey)


## Shows or hides the physics debug overlay (hitboxes, footholds, ladders; the debug key and the dev tools).
func set_physics_overlay(on: bool) -> void:
	show_debug = on
	var overlay: Node = _content.get_node_or_null(^"PhysicsDebugOverlay") if _content != null else null
	if overlay != null:
		overlay.visible = show_debug


## Loads map [param id], spawns the player at [member spawn_portal] and enters the map on the server (which then
## sends its mobs and drops).
func load_map(id: int) -> void:
	# A map change ends Picture Mode and the old map's weather.
	hud.set_picture_mode(false)
	hud.clear_weather()
	# A map change frees the client's pending exclusive request and restarts the regen timers (decomp: SetField).
	hud.exclusive_gate.clear()
	regen = RegenRequests.new()
	# The new field's assets count as its own; what only the old one used is dropped at the end (HLT-02).
	Assets.begin_field()
	map = Assets.instantiate_map(id)
	if map == null:
		push_error("Map %d has not been converted." % id)
		return
	map_id = id
	_entered_ms = time_ms
	_play_bgm(map.info.bgm if map.info != null else "")
	_reserved_portal = null
	data = map.to_data()
	space = PhysicalSpace.new(data, Assets.physics_constants())
	portals = PortalList.new(data.portals)
	_content = Node2D.new()
	_content.name = &"Content"
	add_child(_content)
	map.name = &"Map"
	_content.add_child(map)
	# The objects that hurt on contact (field.md "Obstacles"), in placement order.
	_obstacles.clear()
	for object: MapObject in map.find_children("*", "MapObject", true, false):
		if object.is_obstacle():
			_obstacles.append(object)
	_hidden_portals.clear()
	for portal: MapPortal in map.find_children("*", "MapPortal", true, false):
		if MapPortal.HIDDEN_SETS.has(portal.type):
			_hidden_portals.append(portal)
	chat_balloon_layer = Node2D.new()
	chat_balloon_layer.name = &"ChatBalloons"
	_content.add_child(chat_balloon_layer)
	# Free effects (map-rendering.md 13b, z 398500): above the balloons, under the damage numbers.
	free_effect_layer = Node2D.new()
	free_effect_layer.name = &"FreeEffects"
	_content.add_child(free_effect_layer)
	damage_number_layer = Node2D.new()
	damage_number_layer.name = &"DamageNumbers"
	_content.add_child(damage_number_layer)
	# A map change ends the field timer; a map with a clock area shows its time-of-day clock.
	hud.remove_field_timer()
	reactors.clear()
	_map_clock = null
	# Maps with info "cloud" get the drifting cloud overlay (field.md "Weather" 6).
	if data.info != null and int(data.info.properties.get("cloud", 0)) != 0:
		var clouds := CloudOverlay.new()
		clouds.name = &"Clouds"
		clouds.setup(_get_map_bounds())
		_content.add_child(clouds)
	# A map with a ship shows it away and asks the server where it is.
	_ship = null
	if not data.ship.is_empty():
		_ship = ShipView.new()
		_ship.setup(data.ship)
		# z 398200: above the map, characters, portals and front backs, under the chat balloons (398400; RE
		# 2026-10-23, Phase 3 audit FLD-02).
		_content.add_child(_ship)
		_content.move_child(_ship, chat_balloon_layer.get_index())
	if data.clock.has_area():
		_map_clock = MapClock.new()
		_map_clock.area = data.clock
		_map_clock.get_now = func() -> int:
			return time_ms
		_content.add_child(_map_clock)
	_spawn_life()
	_spawn_player()
	_refresh_quests()
	if hud.minimap != null:
		hud.minimap.set_map(data)
	hud.refresh_world_map()
	_apply_entry_limits()
	_enter_server()
	if _ship != null:
		send(Packet.ship_request())
	_spawn_extra_mobs()
	camera = FieldCamera.new()
	camera.setup(self)
	_content.add_child(camera)
	# Made for every map (hidden while debug is off) so the debug key can show it on any of them.
	var overlay := PhysicsDebugOverlay.new()
	overlay.name = &"PhysicsDebugOverlay"
	overlay.space = space
	overlay.player = player
	overlay.field = self
	overlay.visible = show_debug
	_content.add_child(overlay)
	Assets.evict_unused()
	map_loaded.emit(id)


## Asks the server to transfer the character through [param portal] (field.md "Portals and map transfer" 3-4,
## 9): the client is locked until the server sends it on (SET_FIELD) or refuses (TRANSFER_IGNORED).
func request_transfer(portal: PortalData) -> void:
	if not _send_exclusive(
		Packet.transfer_field(portal.portal_name, int(player.controller.x), int(player.controller.y))
	):
		return
	# The "Portal" sound follows a sent request, except for changeable portals (field.md Portals 8; Phase 3 audit
	# FLD-01).
	if portal.type not in PortalList.NO_LOCAL_TELEPORT_TYPES and portal.type != PortalList.Type.SCRIPT_NEXT_STAGE:
		Sfx.play(self, "Game/Portal")


## Asks the server to run [param portal]'s script (field.md "Portals and map transfer" 3), locked like a transfer.
func request_script_portal(portal: PortalData) -> void:
	_send_exclusive(Packet.script_portal(portal.portal_name, int(player.controller.x), int(player.controller.y)))


## Sends an exclusive request unless one is pending: the client waits for the answer before sending another.
func _send_exclusive(message: Dictionary) -> bool:
	if connection == null or player == null or not hud.exclusive_gate.begin(player.stats.hp > 0, 0):
		return false
	connection.send(message)
	return true


## Fades out and moves to map [param target_map], arriving at [param portal_name] (the spawn point when the map has
## no such portal).
func transfer_to(target_map: int, portal_name: String, chase: Variant = null) -> void:
	if _fade_out_ms >= 0.0 or not Assets.has_map(target_map):
		return
	_transfer_chase = chase
	_transfer_map_id = target_map
	_transfer_portal_name = portal_name
	_fade_out_ms = 0.0
	_fade_in_ms = -1.0
	# The client only redraws the last frame while fading out: nothing on the map moves or animates.
	var headless: bool = DisplayServer.get_name() == "headless"
	var shown: Viewport = get_tree().root if _fade_in_window else get_viewport()
	_screen_fade.freeze(null if headless else shown.get_texture().get_image())
	_content.process_mode = Node.PROCESS_MODE_DISABLED


## Starts ticking [param mob] (already spawned in a life container).
func add_mob(mob: Mob) -> void:
	_follow_layer(mob, mob.playback)
	mob.died.connect(_on_mob_died.bind(mob))
	mob.damage_shown.connect(_show_damage)
	mobs.append(mob)
	LifeDrawOrder.sort(mob.get_parent())


func _on_resolution_changed() -> void:
	if camera != null:
		camera.refresh_view()


func _show_damage(
	value: int,
	style: DamageNumber.Style,
	at: Vector2i,
	critical: bool,
	guard: bool = false,
	delay_ms: int = 0,
	styled: bool = true,
) -> void:
	DamageNumber.show_at(
		damage_number_layer,
		Assets.damage_numbers(),
		value,
		style,
		at,
		critical,
		guard,
		delay_ms,
		styled,
	)


## Uses [param portal] (field.md "Portals and map transfer" 2-6): script portals leading nowhere ask the server
## to run their script; changeable portals (pt 4 / 5) always ask for a transfer, even to this map; other portals
## to this map (or a hidden / touch portal leading nowhere) teleport within it; a touched portal to another map
## transfers at once and one pressed with up is reserved until the next movement flush. Pressing up does nothing
## within [constant ENTER_GRACE_MS] of entering the map or [constant EXCLUSIVE_GAP_MS] of the last exclusive
## request.
func _on_portal_entered(portal: PortalData, touched: bool) -> void:
	if (
		not touched
		and (
			time_ms - _entered_ms < ENTER_GRACE_MS
			or not hud.exclusive_gate.can_send(player.stats.hp > 0, EXCLUSIVE_GAP_MS)
		)
	):
		return
	# Using a portal ends Picture Mode.
	hud.set_picture_mode(false)
	if portal.target_map == PortalList.NO_MAP:
		if portal.type in PortalList.SCRIPT_TYPES:
			request_script_portal(portal)
		elif portal.type in [PortalList.Type.HIDDEN_ANIMATED, PortalList.Type.TOUCH]:
			_teleport_within(portal, touched)
	elif portal.type in PortalList.NO_LOCAL_TELEPORT_TYPES:
		request_transfer(portal)
	elif portal.target_map == map_id:
		_teleport_within(portal, touched)
	elif touched:
		request_transfer(portal)
	else:
		# Checked on the next update (field.md Portals 4), so a character walking through with Up held is still on
		# the portal (live CW enters it; the 510 ms flush alone would miss it: accuracy.md P3-07).
		_reserved_portal = portal


## Teleports the character to [param portal]'s target portal in this map, when it has one.
## [param collision]: a touched (pt 3) portal; reported with the teleport.
func _teleport_within(portal: PortalData, collision: bool) -> void:
	var target: PortalData = portals.find_named(portal.target_portal_name)
	if target != null and player.teleport_to(target):
		# An in-map teleport plays the Portal sound too (RE, 2026-10-23) and is reported (field.md Portals 6).
		Sfx.play(self, "Game/Portal")
		send(Packet.teleport_report(portal, target, collision))


## The movement sender's check on every update (field.md Portals 4): a reserved transfer is ready when the
## character still stands on its portal and [constant RESERVED_TRANSFER_GAP_MS] passed since the last exclusive
## request, forcing the flush now; otherwise it waits, checked again each update until the flush.
func _is_reserved_transfer_ready() -> bool:
	if _reserved_portal == null or player == null:
		return false
	var on_portal: bool = portals.find_key_portal(int(player.controller.x), int(player.controller.y)) == _reserved_portal
	return hud.exclusive_gate.can_send(player.stats.hp > 0, RESERVED_TRANSFER_GAP_MS) and on_portal


## After the movement flush: the position report, then the reserved transfer if it is ready; a flush that finds it
## not ready drops it.
func _on_move_path_sent() -> void:
	# The path since the last flush: the server keeps where the character is and relays it to the others.
	if connection != null and player != null and player.controller.path != null:
		var path: MovePath = player.controller.path
		var sent: Array = []
		for element: MovePath.Element in path.elements:
			sent.append(element.to_array())
		path.elements.clear()
		path.time_ms = 0
		if not sent.is_empty():
			connection.send(Packet.user_move(sent))
		# The pet's path goes with the character's.
		if pet_client != null:
			pet_client.flush_path()
	var transfer_ready: bool = _is_reserved_transfer_ready()
	var reserved: PortalData = _reserved_portal
	_reserved_portal = null
	if transfer_ready:
		request_transfer(reserved)


## Replaces the current map with the transfer's target, the character arriving at the target portal (or the
## map's spawn point), and fades the screen back in.
func _change_map() -> void:
	_player_look = player.look.duplicate() if player != null else []
	remove_child(_content)
	_content.queue_free()
	_content = null
	map = null
	mobs.clear()
	_mobs_by_id.clear()
	_dying_mobs.clear()
	_revive_waiting.clear()
	_summon_waiting.clear()
	drops.clear()
	_leaving_drops.clear()
	_pickup_retry_ms.clear()
	npcs.clear()
	remote_characters.clear()
	_room_balloons.clear()
	if report_client != null:
		report_client.on_map_changed()
	# The server ends a craft on a map change.
	if crafting_client != null:
		crafting_client.stop_local()
	if housing_client != null:
		housing_client.on_map_left()
	if pet_client != null:
		pet_client.on_map_left()
	# The server sends the members' HP again on entering the next map.
	_party_hp.clear()
	player = null
	camera = null
	extra_mobs = []
	var next: MapData = Assets.map(_transfer_map_id)
	spawn_portal = _transfer_portal_name if next.find_portal(_transfer_portal_name) != null else "sp"
	_changed_map = true
	load_map(_transfer_map_id)
	_screen_fade.unfreeze()
	_fade_in_ms = 0.0


## Shows [param text] in a balloon over [param npc]'s current frame, unless its last balloon is still up (the
## client's balloon ignores new text while it shows, 0x48A935).
func _on_npc_spoke(text: String, npc: Npc) -> void:
	# An NPC with a quest icon over it doesn't speak its idle lines (live).
	if is_instance_valid(npc.chat_balloon) or npc.has_node(^"QuestIcon"):
		return
	npc.chat_balloon = ChatBalloon.show_over(
		chat_balloon_layer,
		Assets.chat_balloon(NPC_BALLOON_STYLE),
		text,
		npc,
		Vector2i(0, -npc.get_frame_top()),
	)


## A random line of [param npc]'s citizen set for the local character's town and grade, when they are within
## [constant CITIZEN_LINE_RANGE] px (npcs.md 5; the distance from the feet, assumed); "" otherwise. "/name", "/town"
## and "/grade" become the character's name, town and grade.
func _get_citizen_line(npc: Npc) -> String:
	if player == null or npc.global_position.distance_to(player.global_position) > CITIZEN_LINE_RANGE:
		return ""
	var npc_data: NpcData = Assets.npc(npc.template_id)
	var text: String = quests.records.ex.get(Citizenship.RECORD, "")
	var town: int = Citizenship.get_active_town(text)
	var grade: int = Citizenship.get_active_grade(text)
	if npc_data == null or town == 0:
		return ""
	for speech_set: Dictionary in npc_data.citizen_speeches:
		var lines: PackedStringArray = speech_set.get("lines", PackedStringArray())
		if int(speech_set.get("town", 0)) == town and int(speech_set.get("grade", 0)) == grade and not lines.is_empty():
			return lines[randi() % lines.size()] \
					.replace("/name", player.stats.character_name) \
					.replace("/town", Citizenship.TOWN_NAMES[town]) \
					.replace("/grade", Citizenship.get_grade_name(grade))
	return ""


func _on_mob_died(mob: Mob) -> void:
	_dying_mobs.erase(mob.object_id)
	for child: Mob in _revive_waiting.get(mob.object_id, []):
		if is_instance_valid(child):
			child.reveal()
	_revive_waiting.erase(mob.object_id)
	mobs.erase(mob)
	mob.queue_free()


## Returns the node that holds objects standing in [param layer].
func get_life_container(layer: int) -> Node2D:
	return map.get_layer(layer).life


func _on_tick() -> void:
	# The client draws the fade out without updating anything; the server (another process in CW) keeps going, and
	# what it says still arrives (an inventory change or pickup result must not be lost: accuracy.md DRP-05).
	if _fade_out_ms >= 0.0 or data == null:
		if connection != null:
			if data != null:
				for message: Dictionary in connection.receive():
					router.dispatch(message)
			connection.tick(GameClock.TICK_MS)
		return
	var elapsed_ms: int = GameClock.TICK_MS
	time_ms += elapsed_ms
	if time_ms - _records_flushed_ms >= RECORD_FLUSH_MS:
		_flush_quest_records()
	# Automatically added helper quests expire on their own clock, not only when records change (Phase 3 audit QST-08).
	if hud.quest_helper != null and not hud.quest_helper.added_ms.is_empty():
		hud.quest_helper.expire(Time.get_ticks_msec())
	if connection != null:
		for message: Dictionary in connection.receive():
			router.dispatch(message)
	if player != null:
		player.keys_blocked = (
			hud.status_bar != null and hud.status_bar.is_capturing_keys() or player.stats.hp <= 0
			or hud.is_npc_dialog_open() or hud.is_trade_window_open() or hud.is_modal_open()
			or hud.is_text_input_focused() or crafting_client != null and crafting_client.is_crafting()
			or housing_client != null and housing_client.editor != null and housing_client.editor.active
		)
		player.tick(elapsed_ms, time_ms, mobs)
		if housing_client != null:
			housing_client.tick()
		if crafting_client != null:
			crafting_client.tick(time_ms)
		if pet_client != null:
			pet_client.tick(elapsed_ms, time_ms)
		player.check_mob_touch(mobs)
		player.check_obstacles(_obstacles)
		_reveal_hidden_portals()
		for view: ReactorView in reactors.values().duplicate():
			if is_instance_valid(view):
				view.tick(time_ms)
		if hud.minimap != null:
			hud.minimap.tick()
		_follow_death()
		if connection != null:
			for request: Dictionary in regen.tick(time_ms, player):
				connection.send(request)
		_ask_buff_expired()
	_release_summons()
	for mob: Mob in mobs.duplicate():
		mob.tick(elapsed_ms, time_ms, player)
	for npc: Npc in npcs:
		npc.tick(elapsed_ms)
	for remote_character: RemoteCharacter in remote_characters.values():
		remote_character.tick(elapsed_ms)
	for drop: DropView in drops.values():
		if is_instance_valid(drop):
			drop.tick(elapsed_ms)
	for index: int in range(_leaving_drops.size() - 1, -1, -1):
		if is_instance_valid(_leaving_drops[index]):
			_leaving_drops[index].tick(elapsed_ms)
		else:
			_leaving_drops.remove_at(index)
	# Movers change foothold groups and layers: keep each layer's life in the client's z order.
	for index: int in MapScene.LAYER_COUNT:
		LifeDrawOrder.sort(get_life_container(index))
	if connection != null:
		connection.tick(elapsed_ms)


## Puts the HUD over the field: in the window when the screen scaler draws the world in its own view, else here.
## The status bar reads the character's stats and the client's EXP table (the same values the server uses).
## World canvas coordinates to the HUD's window pixels: the camera, then the world view's stretch over the window.
func _get_world_transform() -> Transform2D:
	var world: Viewport = get_viewport()
	var stretch: Vector2 = hud.get_viewport().get_visible_rect().size / world.get_visible_rect().size
	return Transform2D.IDENTITY.scaled(stretch) * world.canvas_transform


func _add_hud() -> void:
	GameCursor.world_hover = _is_npc_under
	dev_tools = DevToolsClient.new(self, send)
	if not Hud.ticker_text.is_empty():
		hud.show_ticker(Hud.ticker_text)
	hud.add_status_bar()
	hud.status_bar.stats = player_stats
	hud.status_bar.exp_table = load(ExpTableData.PATH) as ExpTableData
	hud.status_bar.chat_input.submitted.connect(_on_chat_submitted)
	party_client = PartyClient.new(
		hud,
		send,
		get_own_character_id,
		func() -> String:
			return player_stats.character_name,
	)
	whisper_client = WhisperClient.new(
		hud,
		send,
		func() -> String:
			return player_stats.character_name,
		player_stats.is_gm,
	)
	# The Whisper key asks for the name, like /w alone.
	hud.whisper_wanted.connect(
		func() -> void:
			whisper_client.run_command("/w"),
	)
	buddy_client = BuddyClient.new(
		hud,
		send,
		func() -> String:
			return player_stats.character_name,
		func() -> int:
			return channel,
	)
	hud.buddy_client = buddy_client
	maple_chat_client = MapleChatClient.new(hud, send, get_own_character_id)
	maple_chat_client.is_blacklisted = buddy_client.is_blacklisted
	hud.maple_chat_wanted.connect(maple_chat_client.open)
	trade_client = TradeClient.new(
		hud,
		send,
		func() -> Dictionary:
			return {
				"name": player_stats.character_name,
				"look": player.look if player != null else [],
				"inventory": inventory,
				"mesos": player_stats.meso,
			},
	)
	trade_client.is_blacklisted = buddy_client.is_blacklisted
	hud.trade_wanted.connect(trade_client.request)
	mail_client = MailClient.new(
		hud,
		send,
		func() -> Dictionary:
			return { "alive": player_stats.hp > 0, "inventory": inventory },
	)
	hud.mailbox_wanted.connect(mail_client.toggle)
	crafting_client = CraftingClient.new(
		hud,
		send,
		func() -> Dictionary:
			return { "player": player, "stats": player_stats, "inventory": inventory, "npcs": npcs, "now_ms": time_ms },
	)
	hud.crafting_wanted.connect(crafting_client.toggle)
	beauty_album_client = BeautyAlbumClient.new(
		hud,
		send,
		func() -> Dictionary:
			return { "look": player.look if player != null else [], "gender": player_stats.gender },
	)
	housing_client = HousingClient.new(self, hud, send)
	pet_client = PetClient.new(self, hud, send)
	cash_shop_client = CashShopClient.new(self, hud, send)
	hud.cash_shop_escape = cash_shop_client.ask_leave
	hud.status_bar.button_clicked.connect(
		func(button_name: String) -> void:
			if button_name == "CashShop":
				cash_shop_client.enter(),
	)
	hud.cash_shop_wanted.connect(
		func() -> void:
			cash_shop_client.enter(),
	)
	mini_room_client = MiniRoomClient.new(hud, send)
	mini_room_client.is_blacklisted = buddy_client.is_blacklisted
	player_shop_client = PlayerShopClient.new(
		hud,
		send,
		func() -> Dictionary:
			return {
				"inventory": inventory,
				"mesos": player_stats.meso,
				"alive": player_stats.hp > 0,
				"map_allows_shop": data != null and int(data.info.properties.get("personalShop", 0)) != 0,
			},
	)
	player_shop_client.is_blacklisted = buddy_client.is_blacklisted
	report_client = ReportClient.new(
		hud,
		send,
		func() -> String:
			return player_stats.character_name,
		func() -> Array[String]:
			var names: Array[String] = []
			for remote_character: RemoteCharacter in remote_characters.values():
				names.append(remote_character.character_name)
			return names,
	)
	hud.report_wanted.connect(
		func() -> void:
			report_client.open(hud.chat_log.records),
	)
	for room: Variant in [trade_client, maple_chat_client, mini_room_client, player_shop_client]:
		room.report_wanted.connect(report_client.open)
	hud.get_map_name = func() -> String:
		return data.map_name if data != null else ""
	hud.whisper_to = whisper_client.choose
	hud.invite_to_party = party_client.invite
	hud.request_info = func(character_id: int) -> void:
		send(Packet.character_info_request(character_id))
	buddy_client.changed.connect(hud.refresh_user_list)
	party_client.is_blacklisted = buddy_client.is_blacklisted
	var chat_input: ChatInput = hud.status_bar.chat_input
	whisper_client.partner_chosen.connect(
		func(partner: String) -> void:
			chat_input.whisper_name = partner
			chat_input.select_target(ChatInput.WHISPER_TARGET),
	)
	chat_input.is_target_enabled = func(candidate: int) -> bool:
		match candidate:
			PARTY_TARGET:
				return party_client.is_in_party()
			ChatInput.WHISPER_TARGET:
				return not whisper_client.partner.is_empty()
			GROUP_TARGET:
				return false
		return true
	chat_input.command_entered.connect(
		func(line: String) -> void:
			if (
				not party_client.run_command(line) and not maple_chat_client.run_command(line)
				and not pet_client.run_command(line) and not whisper_client.run_command(line) and not _run_command(line)
			):
				# The rest are the server's (ServerCommands).
				send(Packet.command(line)),
	)
	party_client.changed.connect(_refresh_party_bars)
	party_client.changed.connect(hud.refresh_user_list)
	hud.party_client = party_client
	hud.get_character_id = get_own_character_id
	hud.party_view_changed.connect(_refresh_party_hp_window)
	hud.fame_wanted.connect(
		func(character_id: int, up: bool) -> void:
			send(Packet.fame(character_id, up)),
	)
	party_client.hp_changed.connect(
		func(character_id: int, hp: int, max_hp: int) -> void:
			_party_hp[character_id] = [hp, max_hp]
			_refresh_party_bars(),
	)
	hud.status_bar.chat_input.group_submitted.connect(_on_group_chat_submitted)
	hud.status_bar.chat_input.notice_wanted.connect(hud.show_notice)
	hud.add_item_window(inventory, player_stats)
	# A double-click or a drop on another window offers the item to an open trade, or to your shop being set up.
	hud.item_window.is_trading = func() -> bool:
		return trade_client.is_open() or player_shop_client.is_setting_up()
	hud.item_window.store_permit_used.connect(player_shop_client.open_from_permit)
	hud.item_window.game_item_used.connect(mini_room_client.create_from_item)
	hud.item_window.trade_put_requested.connect(
		func(tab: int, slot: int, at: Vector2) -> void:
			if trade_client.is_open():
				trade_client.put_item(tab, slot, at)
			else:
				player_shop_client.offer_item(tab, slot, at),
	)
	hud.item_window.weather_requested.connect(_ask_weather)
	hud.item_window.stat_reset_requested.connect(_ask_stat_reset)
	hud.item_window.effect_item_toggled.connect(_toggle_effect_item)
	# Quit: closing the connection makes the server save the character (Quit Game sends nothing), then the game
	# closes.
	hud.quit_wanted.connect(
		func() -> void:
			hud.ask_yes_no(
				QUIT_QUESTION,
				func() -> void:
					if connection != null:
						connection.close()
						connection = null
					get_tree().quit(),
			),
	)
	hud.logout_wanted.connect(
		func() -> void:
			hud.ask_yes_no(
				LOGOUT_QUESTION,
				func() -> void:
					send(Packet.logout()),
			),
	)
	hud.item_window.portable_storage_requested.connect(
		func(slot: int) -> void:
			hud.ask_yes_no(
				PORTABLE_STORAGE_ASK,
				func() -> void:
					_use_portable_storage(slot),
			),
	)
	hud.item_window.script_item_used.connect(
		func(tab: int, slot: int, item_id: int) -> void:
			if connection != null and hud.exclusive_gate.begin(player_stats.hp > 0):
				connection.send(Packet.script_item(tab, slot, item_id)),
	)
	hud.item_window.item_megaphone_requested.connect(_open_item_megaphone)
	hud.item_window.megaphone_requested.connect(
		func(slot: int, item_id: int) -> void:
			hud.ask_megaphone(
				item_id % 10 == Megaphones.KIND_SUPER,
				func(text: String, whisper: bool) -> void:
					if connection != null and hud.exclusive_gate.begin(player_stats.hp > 0):
						# Sending plays UseShopItem (social.md "Megaphones and notices" 1).
						Sfx.play(self, "Game/UseShopItem")
						connection.send(Packet.megaphone(slot, item_id, text, whisper)),
			),
	)
	hud.add_equipment_window(inventory)
	# An item megaphone row's item (its tooltip compares with what the character wears).
	hud.inventory_view = inventory
	hud.status_bar.item_link_clicked.connect(hud.show_item_link)
	# A chat line's sender: the user menu by right-click; a megaphone's whisper badge starts a whisper.
	# The chat sender's menu is the user menu's mode 1: no Trade, nothing greyed, for senders anywhere.
	hud.status_bar.sender_menu_wanted.connect(
		func(sender: String, at: Vector2) -> void:
			if player_stats != null and sender.nocasecmp_to(player_stats.character_name) != 0:
				var items: Array[Array] = _get_user_menu_items(0, sender).filter(
					func(entry: Array) -> bool:
						return entry[0] != "BtTrade",
				)
				hud.show_user_menu(items, at),
	)
	hud.status_bar.badge_whisper_wanted.connect(
		func(sender: String) -> void:
			if player_stats != null and sender.nocasecmp_to(player_stats.character_name) != 0:
				whisper_client.ask_for(sender),
	)
	hud.equipment_window.beauty_album_wanted.connect(beauty_album_client.toggle)
	hud.equipment_window.beauty_tab_left.connect(beauty_album_client.close)
	# The pet potion slots: usable with the pet's pouches; a dropped potion is kept with the key settings.
	hud.equipment_window.get_pet_skill = pet_client.get_skill
	pet_client.pet_changed.connect(hud.equipment_window.refresh)
	hud.equipment_window.pet_potion_set.connect(
		func(kind: int, item_id: int) -> void:
			hud.key_router.settings.pet_potions[kind] = item_id
			# A new potion explains itself (SP 2416 / 2417, type 11).
			if item_id != 0:
				hud.chat_log.add_line(PetClient.POTION_SET[kind], ChatType.SYSTEM)
			send(Packet.set_pet_potion(kind, item_id)),
	)
	hud.equipment_window.notice_wanted.connect(hud.show_notice)
	hud.look_source = func() -> Array:
		return player.look if player != null else []
	hud.add_stat_window(player_stats, hud.status_bar.exp_table)
	hud.add_skill_window(player_stats)
	hud.add_quest_window(quests)
	hud.add_minimap()
	hud.get_map_id = func() -> int:
		return map_id
	hud.minimap.world_map_requested.connect(hud.toggle_world_map)
	hud.get_world_transform = _get_world_transform
	hud.add_quest_helper(quests)
	# The first map connects before the HUD exists: the helper's saved list loads here then.
	if connection != null:
		hud.quest_helper.restore(0, connection.character_id)
	quests.linked_alarm.connect(
		func(quest_id: int) -> void:
			if hud.quest_helper != null:
				hud.quest_helper.add_quest(quest_id, true),
	)
	hud.minimap.quests = quests
	hud.minimap.get_user_position = func() -> Vector2i:
		return Vector2i(int(player.controller.x), int(player.controller.y)) if player != null else Vector2i.ZERO
	hud.minimap.get_others = _get_minimap_others
	# The first map loads before the HUD exists.
	if data != null:
		hud.minimap.set_map(data)
	hud.quest_window.text_context = _get_dialog_context
	hud.quest_window.forfeit_requested.connect(
		func(quest_id: int) -> void:
			hud.ask_yes_no(
				QuestInfoWindow.FORFEIT_QUESTION,
				func() -> void:
					send(Packet.quest_action(Packet.QUEST_FORFEIT, quest_id)),
			),
	)
	hud.add_key_binding_window(inventory, player_stats)
	hud.add_quick_slot(inventory, player_stats, skill_cooldowns)
	hud.skill_window.use_requested.connect(
		func(skill_id: int) -> void:
			if player != null and not player.keys_blocked:
				player.try_skill(skill_id, time_ms, mobs),
	)
	hud.buff_tray.cancel_requested.connect(
		func(skill_id: int) -> void:
			send(Packet.skill_cancel(skill_id)),
	)
	hud.quick_slot.bindings_dropped.connect(
		func(changes: Dictionary) -> void:
			send(Packet.change_key_map(hud.key_router.settings.active, changes)),
	)
	hud.quick_slot.pad_bindings_dropped.connect(
		func(changes: Dictionary) -> void:
			send(Packet.change_key_map(KeySettingsData.CONTROLLER_PRESET, changes)),
	)
	hud.key_binding_window.changes_confirmed.connect(
		func(preset: int, changes: Dictionary) -> void:
			send(Packet.change_key_map(preset, changes)),
	)
	hud.key_binding_window.preset_wanted.connect(
		func(preset: int) -> void:
			send(Packet.select_key_preset(preset)),
	)
	hud.key_router.blocked = func() -> bool:
		return player == null or player.keys_blocked
	hud.key_router.menus_blocked = func() -> bool:
		return (
			hud.status_bar.is_capturing_keys() or hud.is_npc_dialog_open()
			or hud.is_trade_window_open() or hud.is_modal_open()
		)
	hud.key_router.item_handler = hud.item_window.use_item_id
	hud.key_router.action_handler = _on_action_key
	hud.key_router.typing = hud.status_bar.is_capturing_keys
	hud.status_bar.chat_input.arrow_closed.connect(
		func(keycode: Key) -> void:
			if player != null:
				player.hold_off(&"move_left" if keycode == KEY_LEFT else &"move_right"),
	)
	hud.key_router.face_handler = func(expression: int) -> void:
		if player != null and not player.refuse_while_morphed():
			player.avatar.set_expression(expression, -1)
			# The others see it too (remote-players.md 15).
			send(Packet.emotion(expression, -1))
	hud.key_router.message_handler = func(text: String) -> void:
		hud.chat_log.add_line(text, ChatType.SYSTEM)
	hud.key_router.npc_chat_handler = _talk_to_nearest_npc
	var send_quick_slot_keys: Callable = func(keys: Array[int]) -> void:
		hud.refresh_quick_slot()
		send(Packet.change_quick_slot_keys(keys))
	hud.quick_slot_keys_changed.connect(send_quick_slot_keys)
	hud.key_binding_window.quick_slot_keys_confirmed.connect(send_quick_slot_keys)
	hud.channel_window_wanted.connect(_open_channel_window)
	hud.preset_wanted.connect(
		func(preset: int) -> void:
			send(Packet.select_key_preset(preset)),
	)
	hud.skill_window.sp_requested.connect(
		func(skill_id: int, count: int) -> void:
			send(Packet.skill_up(skill_id, count)),
	)
	hud.stat_window.get_weapon_id = func() -> int:
		return player.weapon.id if player != null and player.weapon != null else 0
	hud.stat_window.get_projectile_attack = func() -> int:
		var found: Array = player.find_bullet(1) if player != null else []
		var ammo: BulletData = player.get_bullet(found) if player != null else null
		return ammo.get_attack() if ammo != null else 0
	hud.stat_window.ap_requested.connect(
		func(stat: String, amount: int) -> void:
			send(Packet.ability_up(stat, amount)),
	)
	hud.item_window.move_requested.connect(_on_item_move_requested)
	hud.item_window.meso_drop_requested.connect(_on_meso_drop_requested)
	hud.item_window.chair_requested.connect(
		func(item_id: int) -> void:
			if player != null:
				player.use_chair(item_id),
	)
	hud.key_router.sit_handler = func() -> void:
		if player != null and not player.keys_blocked:
			player.press_sit()
	hud.item_window.scroll_requested.connect(
		func(scroll_slot: int, tab: int, equip_position: int) -> void:
			send(Packet.scroll(scroll_slot, tab, equip_position)),
	)
	hud.item_window.use_requested.connect(
		func(slot: int, item_id: int) -> void:
			if connection != null:
				Sfx.play_item_use(self, item_id)
				connection.send(Packet.use_item(slot, item_id)),
	)
	hud.item_window.message_wanted.connect(
		func(text: String) -> void:
			hud.chat_log.add_line(text, ChatType.SYSTEM),
	)
	hud.item_window.notice_wanted.connect(hud.show_notice)
	hud.item_window.arrange_requested.connect(
		func(tab: int, sorted: bool) -> void:
			send(Packet.arrange_items(Packet.SORT_ITEMS if sorted else Packet.GATHER_ITEMS, tab)),
	)
	hud.item_window.question_wanted.connect(hud.ask_yes_no)
	hud.item_window.cosmetic_preview_wanted.connect(_show_cosmetic_preview)
	hud.item_window.film_used.connect(beauty_album_client.use_film)
	hud.item_window.crate_used.connect(cash_shop_client.use_crate)
	hud.item_window.stamp_exchange_wanted.connect(cash_shop_client.exchange_for_stamp)
	hud.item_window.palette_target_chosen.connect(cash_shop_client.use_palette)
	hud.item_window.stamp_item_used.connect(
		func(slot: int, _item_id: int) -> void:
			connection.send(Packet.cash_shop(CashShopRules.Action.USE_STAMP_ITEM, { "slot": slot })),
	)
	hud.item_window.pet_item_used.connect(pet_client.use_pet_item)
	hud.item_window.pet_food_used.connect(pet_client.feed)
	# The first foothold at the character's x at least y − 10 high, at any depth (items.md 10).
	hud.item_window.has_floor_below = func() -> bool:
		return player != null and player.controller.space.find_foothold_below(
				int(player.controller.x),
				int(player.controller.y) - MESO_DROP_FLOOR_RISE,
			)[0] != null
	hud.item_window.get_field_limit = func() -> int:
		return player.controller.space.field_limit if player != null else 0
	hud.item_window.get_map_id = func() -> int:
		return map_id
	# In the client's order: an attack or skill playing (SP 166), then already transformed or climbing (silent).
	hud.item_window.get_morph_refusal = func() -> int:
		if player == null:
			return ItemWindow.MORPH_SILENT
		if player.avatar.is_playing_once():
			return ItemWindow.MORPH_BUSY
		if player.is_morphed() or player.controller.ladder_rope != null:
			return ItemWindow.MORPH_SILENT
		return ItemWindow.MORPH_OK
	hud.item_window.get_map_info = func() -> MapInfoData:
		return player.map_info if player != null else null
	hud.item_window.can_use_cosmetic = func(item: ItemData) -> bool:
		var style: int = int(item.spec.get("cosmetic", 0))
		@warning_ignore("integer_division")
		var is_hair: bool = style / 10000 == 3
		var gender: int = Beauty.get_style_gender(style)
		if style <= 0 or player == null or (is_hair and gender != -1 and gender != player_stats.gender):
			return false
		for entry: Variant in player.look:
			if str((entry as Array)[0]) == ("Hair" if is_hair else "Face") and int((entry as Array)[1]) == style:
				return false
		return true
	hud.item_window.get_citizenship_town = func() -> int:
		return Citizenship.get_active_town(quests.records.ex.get(Citizenship.RECORD, ""))
	hud.item_window.is_in_house = func() -> bool:
		return housing_client != null and housing_client.is_in_house()
	hud.item_window.is_dead = func() -> bool:
		return player != null and MoveAction.get_action(player.controller.move_action) == MoveAction.DEAD
	_register_handlers()
	var scaler: ScreenScalerNode = ScreenScalerNode.of(self)
	if scaler == null or not scaler.add_ui(hud):
		add_child(hud)


## The connection to make: over the network to [member server_address], else the in-process server.
func _make_connection() -> ServerConnection:
	if server_address.is_empty():
		return LocalConnection.new()
	return NetworkConnection.new(server_address)


## Connects to the server (once) and enters this map on it. What a new connection was told on joining is dropped
## (the server sends the character's stats again on entering); after a map change, what is left is still handled
## (the last map's objects are gone, so only the character's own changes apply).
func _enter_server() -> void:
	if connection != null and _changed_map:
		for message: Dictionary in connection.receive():
			router.dispatch(message)
	elif connection == null:
		var worn: Array[int] = []
		for entry: Array in player.look:
			if EquipSlots.get_slot(int(entry[1])) != 0:
				worn.append(int(entry[1]))
		var items: Dictionary[int, int] = { }
		var ammo: ItemData = Assets.item(player_bullet) if player_bullet > 0 else null
		if ammo != null:
			items[player_bullet] = ammo.get_slot_max()
		connection = _make_connection()
		connection.join(player_stats, worn, items)
	if not _changed_map:
		connection.receive()
	_changed_map = false
	player.send_message = connection.send
	Mob.local_character_id = connection.character_id
	# The quest helper's saved list, once per login (the first field; world 0).
	if hud.quest_helper != null:
		hud.quest_helper.restore(0, connection.character_id)
	# Buffs carry over the map change (buffs.md 16): the new character takes the kept set.
	player.apply_temporary_change()
	# Where the character appears, for the others in the map.
	connection.send(
		Packet.enter_field(
			map_id,
			{
				"x": int(player.controller.x),
				"y": int(player.controller.y),
				"action": player.controller.move_action,
				"foothold": player.controller.get_path_foothold(),
			},
		)
	)


## Registers the message handlers in the order the field has always handed messages on: the clients (the Cash
## Shop sees SET_FIELD before the field moves), the room balloons, the buddies, then the field's own table. Every
## op has one handler except SET_FIELD.
func _register_handlers() -> void:
	dev_tools.register(router)
	cash_shop_client.register(router)
	party_client.register(router)
	whisper_client.register(router)
	maple_chat_client.register(router)
	trade_client.register(router)
	report_client.register(router)
	crafting_client.register(router)
	beauty_album_client.register(router)
	housing_client.register(router)
	pet_client.register(router)
	mail_client.register(router)
	mini_room_client.register(router)
	player_shop_client.register(router)
	router.on(Packet.MINI_ROOM_BALLOON, _on_mini_room_balloon)
	buddy_client.register(router)
	var handlers: Dictionary[int, Callable] = {
		Packet.MOB_ENTER_FIELD: _on_mob_entered,
		Packet.MOB_LEAVE_FIELD: _on_mob_leave_field,
		Packet.SCROLL_RESULT: _show_scroll_result,
		Packet.MOB_DAMAGED: _on_mob_damaged,
		Packet.MOB_AFFECTED: _on_mob_affected,
		Packet.MOB_CHANGE_CONTROLLER: _on_mob_change_controller,
		Packet.MOB_MOVED: _on_mob_moved,
		Packet.MOB_CTRL_ACK: _on_mob_ctrl_ack,
		Packet.MOB_STAT_SET: _on_mob_stat_set,
		Packet.MOB_STAT_RESET: _on_mob_stat_reset,
		Packet.NPC_DIALOG: _show_npc_dialog,
		Packet.SIT_RESULT: _on_sit_result,
		Packet.REACTOR_ENTER: _on_reactor_entered,
		Packet.REACTOR_CHANGE: _on_reactor_change,
		Packet.REACTOR_LEAVE: _on_reactor_leave,
		Packet.SHIP_STATE: _on_ship_state,
		Packet.SHIP_MOVE: _on_ship_move,
		Packet.CLOCK: _on_clock,
		Packet.CLOCK_DESTROY: _on_clock_destroy,
		Packet.QUEST_EX: _on_quest_ex,
		Packet.NOTICE_LINE: _on_notice_line,
		Packet.QUEST_RECORDS: _on_quest_records,
		Packet.QUEST_RECORD: _on_quest_record,
		Packet.QUEST_RESULT: _on_quest_result,
		Packet.SHOP_OPEN: _open_shop,
		Packet.SHOP_RESULT: _on_shop_result,
		Packet.STORAGE_RESULT: _on_storage_result,
		Packet.MOB_HP_INDICATOR: _on_mob_hp_indicator,
		Packet.DROP_ENTER_FIELD: _on_drop_entered,
		Packet.DROP_LEAVE_FIELD: _on_drop_leave_field,
		Packet.STAT_CHANGED: _on_stat_changed,
		Packet.KEY_MAP: _apply_key_map,
		Packet.EFFECT_ITEM: _on_effect_item,
		Packet.GO_TO_SELECT: _on_go_to_select,
		Packet.NOTICE_TICKER: _on_notice_ticker,
		Packet.SHUTDOWN: _on_shutdown,
		Packet.NOTICE: _on_notice,
		Packet.CHAT_LINE: _on_chat_line,
		Packet.INVENTORY_SLOTS: _on_inventory_slots,
		Packet.STAT_RESET_RESULT: _on_stat_reset_result,
		Packet.WEATHER: _on_weather,
		Packet.AUTO_SCREENSHOT: _on_auto_screenshot,
		Packet.KEY_PRESET: _on_key_preset,
		Packet.SKILL_CHANGED: _on_skill_changed,
		Packet.INVENTORY_OPERATION: _on_inventory_operation,
		Packet.MESSAGE: _show_system_message,
		Packet.USER_CHAT: _show_user_chat,
		Packet.DEATH_DIALOG: _on_death_dialog,
		Packet.TRANSFER_IGNORED: _on_transfer_ignored,
		Packet.USER_ENTER: _add_remote_character,
		Packet.USER_LEAVE: _on_user_leave,
		Packet.USER_MOVED: _on_user_moved,
		Packet.USER_EFFECT_REMOTE: _on_user_effect_remote,
		Packet.USER_TEMPORARY_SET: _on_user_temporary_set,
		Packet.USER_TEMPORARY_RESET: _on_user_temporary_reset,
		Packet.MEGAPHONE_SENT: _on_megaphone_sent,
		Packet.MEGAPHONE_LINE: _on_megaphone_line,
		Packet.CHARACTER_INFO: _on_character_info,
		Packet.FAME_RESULT: _show_fame_result,
		Packet.GROUP_CHAT_LINE: _on_group_chat_line,
		Packet.USER_ATTACK: _on_user_attack,
		Packet.USER_HURT: _on_user_hurt,
		Packet.USER_EMOTION: _on_user_emotion,
		Packet.USER_CHAIR: _on_user_chair,
		Packet.USER_LOOK: _on_user_look,
		Packet.WORLD_LIST: _on_world_list,
		Packet.CHANNEL_CHANGE_REFUSED: _on_channel_change_refused,
		Packet.CHANNEL_CHANGED: _on_channel_changed,
		Packet.APPEARANCE: _on_appearance,
		Packet.CHARACTER_DATA: _on_character_data,
		Packet.SET_FIELD: _on_set_field,
		Packet.EXP_CHANGED: _on_exp_changed,
		Packet.SAFETY_CHARM_USED: _on_safety_charm_used,
		Packet.TEMPORARY_STAT_SET: _set_temporary_stats,
		Packet.TEMPORARY_STAT_RESET: _on_temporary_stat_reset,
		Packet.USER_EFFECT: _on_user_effect,
		Packet.SKILL_COOLDOWN: _on_skill_cooldown,
		Packet.ITEM_COOLDOWN: _on_item_cooldown,
		Packet.FIELD_EFFECT: _show_field_effect,
	}
	for op: int in handlers:
		router.on(op, handlers[op])


func _on_mini_room_balloon(message: Dictionary) -> void:
	_set_room_balloon(int(message["character_id"]), message.get("balloon", { }))


func _on_mob_leave_field(message: Dictionary) -> void:
	var mob: Mob = _mobs_by_id.get(int(message["id"]))
	_mobs_by_id.erase(int(message["id"]))
	if mob == null:
		return
	if int(message["dead_type"]) == Packet.DEAD_KILLED:
		_dying_mobs[mob.object_id] = mob
		mob.kill()
	else:
		_on_mob_died(mob)


func _on_mob_damaged(message: Dictionary) -> void:
	var damaged: Mob = _mobs_by_id.get(int(message["id"]))
	if damaged != null:
		damaged.show_server_damage(int(message["damage"]))


func _on_mob_affected(message: Dictionary) -> void:
	var affected: Mob = _mobs_by_id.get(int(message["id"]))
	if affected != null:
		affected.play_mob_skill_once(int(message["reason"]))


func _on_mob_change_controller(message: Dictionary) -> void:
	var mob: Mob = _mobs_by_id.get(int(message["id"]))
	if mob == null:
		return
	mob.set_controlled(int(message["level"]) != Packet.CONTROL_RELEASE)
	# Control level 2 makes the mob chase the character at once (it attacks on sight).
	if player != null and int(message["level"]) == Packet.CONTROL_CHASE:
		mob.provoke(player)


func _on_mob_moved(message: Dictionary) -> void:
	var mob: Mob = _mobs_by_id.get(int(message["id"]))
	if mob != null and not mob.controlled:
		mob.receive_move(int(message["action"]), message["path"])


func _on_mob_ctrl_ack(message: Dictionary) -> void:
	var mob: Mob = _mobs_by_id.get(int(message["id"]))
	if mob != null:
		mob.receive_answer(
			bool(message["attack_allowed"]),
			int(message["mp"]),
			int(message["skill_id"]),
			int(message["skill_level"]),
		)


func _on_mob_stat_set(message: Dictionary) -> void:
	var mob: Mob = _mobs_by_id.get(int(message["id"]))
	if mob != null:
		_set_stats(mob.temporary, message)
		mob.refresh_stat_effects()
		mob.add_dots(message.get("dots", []), time_ms)


func _on_mob_stat_reset(message: Dictionary) -> void:
	var mob: Mob = _mobs_by_id.get(int(message["id"]))
	if mob != null:
		for stat: int in message["stats"]:
			for reason: int in message["stats"][stat]:
				mob.temporary.reset_stat(stat, reason)
		mob.remove_dots(message.get("dots", []))
		mob.refresh_stat_effects()


func _on_sit_result(message: Dictionary) -> void:
	if player != null:
		player.apply_sit(int(message["seat_id"]), int(message["chair_id"]))


func _on_reactor_change(message: Dictionary) -> void:
	var changed: ReactorView = reactors.get(int(message["object_id"]))
	if changed != null:
		var own: bool = is_own(int(message["owner_id"]))
		changed.change_state(
			int(message["state"]),
			int(message["hit_delay"]),
			int(message["event"]),
			int(message["next_hit_ms"]),
			own,
			time_ms,
		)


func _on_reactor_leave(message: Dictionary) -> void:
	var leaving: ReactorView = reactors.get(int(message["object_id"]))
	if leaving != null:
		# It stays listed (and ticking) until its last animation ends and it frees itself.
		leaving.leave(int(message["state"]), time_ms)


func _on_ship_state(message: Dictionary) -> void:
	if _ship != null:
		var state: int = int(message["state"])
		if state in [0, 1, 6]:
			_ship.arrive()
		elif state in [2, 5]:
			_ship.leave()


func _on_ship_move(message: Dictionary) -> void:
	if _ship != null:
		if [int(message["target"]), int(message["value"])] == [12, 6]:
			_ship.arrive()
		elif [int(message["target"]), int(message["value"])] == [8, 2]:
			_ship.leave()


func _on_clock_destroy(_message: Dictionary) -> void:
	hud.remove_field_timer()


func _on_quest_ex(message: Dictionary) -> void:
	quests.records.ex[int(message["quest_id"])] = str(message["value"])
	_refresh_quest_context()
	_refresh_quests()


func _on_notice_line(message: Dictionary) -> void:
	hud.chat_log.add_line(str(message["text"]), ChatType.NOTICE)


func _on_quest_records(message: Dictionary) -> void:
	for quest_id: Variant in message.get("ex", { }):
		quests.records.ex[int(quest_id)] = str(message["ex"][quest_id])
	for quest_id: int in message["started"]:
		quests.records.apply(quest_id, QuestRecords.State.STARTED, message["started"][quest_id])
	for quest_id: int in message["completed"]:
		quests.records.apply(quest_id, QuestRecords.State.COMPLETED, message["completed"][quest_id])
	_refresh_quest_context()
	quests.refresh_completable([], true)
	_refresh_quests()


func _on_quest_record(message: Dictionary) -> void:
	# Outside towns updates wait for the next 1000 ms flush or quest result (quests.md 6).
	if data.info != null and data.info.town:
		_apply_quest_record(message)
	else:
		_deferred_records.append(message)


func _on_quest_result(message: Dictionary) -> void:
	_flush_quest_records()
	if int(message["code"]) == Packet.QUEST_SUCCESS:
		quest_dialogs.on_success(int(message["quest_id"]), int(message.get("next_quest", 0)))
	var text: String = QUEST_RESULT_TEXTS.get(int(message["code"]), "")
	match int(message["code"]):
		Packet.QUEST_INVENTORY_FULL:
			text = _get_quest_full_text(int(message["quest_id"]))
		Packet.QUEST_EXPIRED:
			var expired: QuestData = Assets.quest(int(message["quest_id"]))
			hud.chat_log.add_line(QUEST_EXPIRED % (expired.quest_name if expired != null else ""), ChatType.GRAY)
	if not text.is_empty():
		hud.show_notice(text)
	_update_quest_icons()


func _on_shop_result(message: Dictionary) -> void:
	var shop := hud.trade_window as ShopWindow
	if shop != null:
		shop.show_result(int(message["code"]), int(message.get("level", 0)))


func _on_storage_result(message: Dictionary) -> void:
	if int(message["code"]) == Packet.STORAGE_OPENED:
		_open_storage(message)
	elif hud.trade_window is StorageWindow:
		(hud.trade_window as StorageWindow).show_result(message)


func _on_mob_hp_indicator(message: Dictionary) -> void:
	var mob: Mob = _mobs_by_id.get(int(message["id"]))
	if mob != null:
		mob.show_hp_indicator(int(message["percent"]))


func _on_drop_leave_field(message: Dictionary) -> void:
	var drop: DropView = drops.get(int(message["id"]))
	drops.erase(int(message["id"]))
	_pickup_retry_ms.erase(int(message["id"]))
	if is_instance_valid(drop):
		# A picked-up drop flies to its picker; only the local character's pickup makes the sound (drops.md 8).
		var picker_id: int = int(message.get("character_id", 0))
		var own: bool = connection == null or picker_id == connection.character_id
		var picker: Node2D = player if connection == null else get_character(picker_id)
		var leave_type: int = int(message["type"])
		# A pet's pickup flies to the pet (drops.md 5).
		if leave_type == Packet.DROP_LEAVE_PET:
			picker = pet_client.get_view(picker_id) if pet_client != null else null
			leave_type = Packet.DROP_LEAVE_PICKED_UP
		drop.leave(leave_type, picker)
		# Still ticked while it flies to its picker or fades.
		if drop.state == DropView.State.LEAVING:
			_leaving_drops.append(drop)
		if leave_type == Packet.DROP_LEAVE_PICKED_UP and own:
			Sfx.play(self, "Game/PickUpItem")


func _on_stat_changed(message: Dictionary) -> void:
	if (message["stats"] as Dictionary).has("meso"):
		player_shop_client.set_mesos.call_deferred(int(message["stats"]["meso"]))
		if crafting_client != null:
			crafting_client.refresh.call_deferred()
	# The Party HP window shows the character's own HP (once the change is applied).
	if party_client.is_in_party() and (message["stats"] as Dictionary).has("hp"):
		_refresh_party_hp_window.call_deferred()
	# Only a real job change opens the skill window (entering a map resends every stat).
	if message["stats"].has("job") and int(message["stats"]["job"]) != player_stats.job:
		hud.open_skill_window_on_job()
	var old_level: int = player_stats.level
	if player != null:
		player.apply_stat_change(message["stats"])
	else:
		for key: String in message["stats"]:
			player_stats.set(key, message["stats"][key])
	# The quest helper opens on reaching level 2.
	if int(message["stats"].get("level", 0)) == 2 and old_level < 2 and hud.quest_helper != null:
		hud.quest_helper.visible = true
	if message["stats"].has("level") or message["stats"].has("job"):
		_refresh_quests()
	if message["stats"].has("character_name") and _player_tag != null:
		_player_tag.lines = NameTag.character_lines(player_stats.character_name)
	if message["stats"].has("meso"):
		hud.item_window.refresh()
		_refresh_trade_window()
	_refresh_stat_window()
	_refresh_skill_window()
	# Stats decide which worn items are usable (the wearDisabled overlay).
	if hud.equipment_window != null and hud.equipment_window.visible:
		hud.equipment_window.refresh()
	stats_changed.emit((message["stats"] as Dictionary).keys())
	if message.get("exclusive", false):
		hud.exclusive_gate.clear()


func _on_effect_item(message: Dictionary) -> void:
	var shown_on: CharacterView = get_character(int(message["character_id"]))
	if shown_on != null and shown_on.effect_item_id != int(message["item_id"]):
		shown_on.set_effect_item(int(message["item_id"]))


func _on_go_to_select(message: Dictionary) -> void:
	# Only a non-empty re-login token goes back (an empty one does nothing).
	if not str(message.get("token", "")).is_empty():
		_return_to_select(int(message.get("world", 0)), int(message.get("channel", 0)))


func _on_notice_ticker(message: Dictionary) -> void:
	hud.show_ticker(str(message.get("text", "")))


func _on_shutdown(_message: Dictionary) -> void:
	# The server is going down: the client closes.
	get_tree().quit()


func _on_notice(message: Dictionary) -> void:
	hud.show_notice(str(message["text"]))


func _on_chat_line(message: Dictionary) -> void:
	hud.chat_log.add_line(str(message["text"]), int(message["type"]))


func _on_inventory_slots(message: Dictionary) -> void:
	ItemWindow.slot_counts.clear()
	for tab: Variant in message["counts"]:
		ItemWindow.slot_counts[int(tab)] = int(message["counts"][tab])
	if hud.item_window != null:
		hud.item_window.refresh()


func _on_stat_reset_result(message: Dictionary) -> void:
	var ap_result: bool = int(message["item_id"]) == StatReset.AP_RESET
	if message["success"]:
		hud.show_notice(AP_RESET_DONE if ap_result else SP_RESET_DONE)
	else:
		hud.show_notice(AP_RESET_FAILED if ap_result else SP_RESET_FAILED)


func _on_weather(message: Dictionary) -> void:
	hud.show_weather(
		int(message["item_id"]),
		str(message.get("name", "")),
		str(message.get("text", "")),
		int(message.get("seconds", 0)),
	)


func _on_auto_screenshot(message: Dictionary) -> void:
	hud.screenshots.take_auto(int(message.get("delay_ms", 0)))


func _on_key_preset(message: Dictionary) -> void:
	hud.key_router.select_preset(int(message["preset"]))
	if hud.key_binding_window != null:
		hud.key_binding_window.show_preset(int(message["preset"]))


func _on_skill_changed(message: Dictionary) -> void:
	var previous: Dictionary = player_stats.skills.duplicate()
	for skill_id: int in message["skills"]:
		player_stats.skills[skill_id] = int(message["skills"][skill_id])
	if crafting_client != null:
		crafting_client.on_skills_changed(message["skills"], previous)
	if player != null:
		player.apply_stat_change({ })
	_refresh_skill_window()
	# CW redraws the stat window from the live stats every frame (passives change its totals).
	_refresh_stat_window()
	if message.get("exclusive", false):
		hud.exclusive_gate.clear()


func _on_inventory_operation(message: Dictionary) -> void:
	var held_before: Dictionary[int, int] = _count_touched(int(message["tab"]), message["slots"])
	Player.apply_inventory_change(inventory, int(message["tab"]), message["slots"])
	_show_item_progress(held_before)
	if crafting_client != null:
		crafting_client.refresh()
	if pet_client != null and int(message["tab"]) == ItemData.Tab.CASH:
		pet_client.on_cash_slots(message["slots"])
	elif pet_client != null and int(message["tab"]) == ItemData.Tab.DECO:
		pet_client.on_deco_slots()
	# A chair leaving the inventory stands the character up.
	if (
		player != null and player.chair_id != 0 and int(message["tab"]) == ItemData.Tab.SETUP
		and not (inventory.get(ItemData.Tab.SETUP, { }) as Dictionary)
		.values()
		.any(
			func(entry: Array) -> bool:
				return int(entry[0]) == player.chair_id,
		)
	):
		player.stand_up()
	if player != null and (message["slots"] as Dictionary).keys().any(
			func(slot: int) -> bool:
				return slot < 0,
		):
		player.refresh_equipment()
		_player_tag.style = player.get_ring_value("nameTag")
	hud.item_window.refresh()
	if hud.equipment_window != null:
		hud.equipment_window.refresh()
	hud.refresh_quick_slot()
	_refresh_trade_window()
	_refresh_quests()
	# Equipment and ammunition change the stat window's totals.
	_refresh_stat_window()
	if message.get("exclusive", false):
		hud.exclusive_gate.clear()


func _on_death_dialog(message: Dictionary) -> void:
	# Ignored while alive, or while a revive request is pending.
	if player != null and player.stats.hp <= 0 and time_ms >= _revive_pending_until_ms:
		hud.show_revive(bool(message["on_the_spot"]), _revive_in_town)


func _on_transfer_ignored(message: Dictionary) -> void:
	hud.exclusive_gate.clear()
	_show_transfer_refusal(int(message["reason"]), str(message.get("text", "")))


func _on_user_leave(message: Dictionary) -> void:
	if pet_client != null:
		pet_client.on_remote_left(int(message["character_id"]))
	var leaving: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if leaving != null:
		if report_client != null:
			report_client.on_user_left(leaving.character_name, Time.get_ticks_msec())
		remote_characters.erase(leaving.character_id)
		_room_balloons.erase(leaving.character_id)
		leaving.queue_free()
		_refresh_party_hp_window()


func _on_user_moved(message: Dictionary) -> void:
	var moving: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if moving != null:
		moving.receive_move(message["path"])


func _on_user_effect_remote(message: Dictionary) -> void:
	var shown_on: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if shown_on != null:
		match int(message["type"]):
			Packet.REMOTE_EFFECT_LEVEL_UP:
				# Skipped while the UI is hidden (Picture Mode; remote-players.md 4).
				if not hud.picture_mode:
					shown_on.play_level_up(free_effect_layer)
			Packet.REMOTE_EFFECT_JOB_CHANGED:
				shown_on.play_job_changed(int(message["job"]))
			Packet.REMOTE_EFFECT_SKILL_USE:
				shown_on.play_skill_use(int(message["skill_id"]), int(message["skill_level"]))
			Packet.REMOTE_EFFECT_AFFECTED:
				shown_on.play_affected(int(message["skill_id"]))


func _on_user_temporary_set(message: Dictionary) -> void:
	var buffed: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if buffed != null:
		buffed.set_temporary_stats(message["stats"])


func _on_user_temporary_reset(message: Dictionary) -> void:
	var unbuffed: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if unbuffed != null:
		unbuffed.reset_temporary_stats(message["stats"])


func _on_megaphone_sent(_message: Dictionary) -> void:
	hud.close_megaphone_dialog()
	if is_instance_valid(_item_megaphone):
		_item_megaphone.queue_free()


func _on_megaphone_line(message: Dictionary) -> void:
	# Megaphone lines (social.md "Megaphones and notices" 2): type 12 on the channel, the super's type 13 with
	# the sender's channel badge. A blacklisted sender's are dropped.
	# Item megaphones check each line's sender themselves. None reaches a non-GM on an event map
	# (090000000-099999999; social.md "Megaphones and notices" 3).
	if (
		map_id >= Megaphones.EVENT_MAP_FIRST and map_id <= Megaphones.EVENT_MAP_LAST
		and (player_stats == null or not player_stats.is_gm())
	):
		return
	if int(message["kind"]) == Megaphones.KIND_ITEM:
		_show_item_megaphone(message)
		return
	if buddy_client.is_blacklisted(str(message["text"]).get_slice(" : ", 0)):
		return
	if int(message["kind"]) == Megaphones.KIND_SUPER:
		hud.chat_log.add_chat_line(
			str(message["text"]),
			ChatType.SUPER_MEGAPHONE,
			_megaphone_sender(message),
			_megaphone_said(message),
			{ "channel": int(message["channel"]), "whisper": bool(message["whisper"]) },
		)
	else:
		hud.chat_log.add_chat_line(
			str(message["text"]),
			ChatType.MEGAPHONE,
			_megaphone_sender(message),
			_megaphone_said(message),
		)


func _on_character_info(message: Dictionary) -> void:
	var own_info: bool = is_own(int(message["character_id"]))
	hud.show_character_info(
		message,
		own_info,
		_fame_blocked,
		not party_client.is_in_party() or party_client.is_leader(),
	)


func _on_group_chat_line(message: Dictionary) -> void:
	# A party line: logged in the party color, with a balloon over the sender when it's in the map; a buddy
	# line in the buddy color, without one. A blacklisted sender's are dropped.
	if buddy_client.is_blacklisted(str(message["name"])):
		return
	# Friend Chat off drops buddy lines silently (ui-windows.md 73b).
	if int(message["kind"]) == Packet.GROUP_BUDDY and GameOptions.get_options().is_on(GameOptions.FRIEND_CHAT):
		hud.chat_log.add_chat_line(
			BuddyClient.CHAT_LINE % [message["name"], message["text"]],
			ChatType.BUDDY,
			str(message["name"]),
			str(message["text"]),
		)
	if int(message["kind"]) == Packet.GROUP_PARTY:
		var line: String = PartyClient.CHAT_LINE % [message["name"], message["text"]]
		hud.chat_log.add_chat_line(line, ChatType.PARTY, str(message["name"]), str(message["text"]))
		_show_balloon(int(message["character_id"]), line)


func _on_user_attack(message: Dictionary) -> void:
	var attacker: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if attacker != null:
		attacker.play_attack(message, _mobs_by_id, time_ms)


func _on_user_hurt(message: Dictionary) -> void:
	var hurt: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if hurt != null:
		hurt.show_hurt(message, _mobs_by_id.get(int(message["mob_id"])))


func _on_user_emotion(message: Dictionary) -> void:
	var emoting: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if emoting != null:
		emoting.show_emotion(int(message["expression"]), int(message["duration_ms"]))


func _on_user_chair(message: Dictionary) -> void:
	var sitter: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if sitter != null:
		sitter.set_seat(int(message["seat_id"]), int(message["chair_id"]))


func _on_user_look(message: Dictionary) -> void:
	var changed: RemoteCharacter = remote_characters.get(int(message["character_id"]))
	if changed != null:
		changed.set_look(message["look"])
		if message.has("rings") and not (message["rings"] as Dictionary).is_empty():
			changed.set_rings(message["rings"])


func _on_world_list(message: Dictionary) -> void:
	# A character that didn't come through the login screen learns its world here.
	var worlds: Array = message.get("worlds", [])
	if world_channels.is_empty() and not worlds.is_empty():
		world_id = int(worlds[0].get("id", 0))
		world_name = str(worlds[0].get("name", ""))
		world_channels = worlds[0].get("channels", [])


func _on_channel_change_refused(message: Dictionary) -> void:
	hud.exclusive_gate.clear()
	_show_channel_refusal(int(message["reason"]))


func _on_channel_changed(message: Dictionary) -> void:
	# A stage change lifts the fame block (characters.md "Fame" 3).
	_fame_blocked = false
	# The server moved the character: the map is entered again on the new channel, which sends the whole
	# character as on a first login.
	channel = int(message["channel"])
	hud.exclusive_gate.clear()
	# The character arrives at the chase position: the nearest spawn point (login-and-channels.md 6).
	var chase: Variant = null
	if message.has("x"):
		chase = Vector2i(int(message["x"]), int(message["y"]))
	transfer_to(int(message["map_id"]), str(message["portal_name"]), chase)


func _on_appearance(message: Dictionary) -> void:
	if player != null:
		player.set_appearance(message["appearance"])
		beauty_album_client.refresh()


func _on_character_data(message: Dictionary) -> void:
	channel = int(message.get("channel", channel))
	# The whole character on the first stage: a loaded one replaces the scene's starting stats.
	player_stats.apply_data(message["stats"])
	if player != null and not (message.get("appearance", { }) as Dictionary).is_empty():
		player.set_appearance(message["appearance"])
	if player != null:
		player.apply_stat_change({ })
	if _player_tag != null:
		_player_tag.lines = NameTag.character_lines(player_stats.character_name)
	stats_changed.emit((message["stats"] as Dictionary).keys())


func _on_set_field(message: Dictionary) -> void:
	hud.close_revive()
	hud.close_trade_window()
	hud.close_npc_dialog()
	transfer_to(int(message["map_id"]), String(message["portal_name"]))


func _on_exp_changed(message: Dictionary) -> void:
	if int(message["delta"]) < 0:
		hud.chat_log.add_line(EXP_LOST % -int(message["delta"]), ChatType.GRAY)
		hud.chat_log.add_line(EXP_LOST_HINT, ChatType.SYSTEM)


func _on_safety_charm_used(message: Dictionary) -> void:
	var charm: ItemData = Assets.item(int(message["item_id"]))
	hud.chat_log.add_line(CHARM_SAVED % (charm.item_name if charm != null else SAFETY_CHARM_NAME), ChatType.SYSTEM)


func _on_temporary_stat_reset(message: Dictionary) -> void:
	for stat: int in message["stats"]:
		for reason: int in message["stats"][stat]:
			player_stats.temporary.reset_stat(stat, reason)
			if player != null and stat in TemporaryStats.DISEASES.values():
				player.set_disease_art(reason, false)
	_on_temporary_changed()


func _on_user_effect(message: Dictionary) -> void:
	if int(message["type"]) == Packet.USER_EFFECT_QUEST_ITEMS:
		if (message["entries"] as Array).is_empty():
			_show_quest_effect(str(message.get("message", "")), int(message.get("effect", -1)))
		else:
			_show_quest_items(message["entries"])
	if int(message["type"]) == Packet.USER_EFFECT_AFFECTED and player != null:
		player.play_affected(int(message["skill_id"]))
	if int(message["type"]) == Packet.USER_EFFECT_QUEST_CLEAR and player != null:
		player.play_quest_clear()
	if int(message["type"]) in [Packet.USER_EFFECT_CITIZENSHIP_GET, Packet.USER_EFFECT_CITIZENSHIP_GRADE_UP]:
		_show_citizenship_effect(message)
	if int(message["type"]) == Packet.USER_EFFECT_HEAL and player != null:
		# A character's heal never takes the damage style.
		_show_damage(
			int(message["amount"]),
			DamageNumber.Style.HEALED,
			player.get_damage_number_point(),
			false,
			false,
			0,
			false,
		)


func _on_skill_cooldown(message: Dictionary) -> void:
	var length: int = int(message["duration_ms"])
	if length > 0:
		skill_cooldowns[int(message["skill_id"])] = [Time.get_ticks_msec() + length, length]
	else:
		skill_cooldowns.erase(int(message["skill_id"]))
		if player != null:
			player.end_skill_cooldown(int(message["skill_id"]))
	hud.refresh_quick_slot()


func _on_item_cooldown(message: Dictionary) -> void:
	hud.item_window.set_cooldown(int(message["item_id"]), bool(message["removed"]), int(message["duration_ms"]))


## Shows the hidden portals the character is near (field.md Portals 7).
func _reveal_hidden_portals() -> void:
	if _hidden_portals.is_empty():
		return
	# Only the portal the finder returns shows: the first in range, in placement order (M; Phase 3 check VER-05).
	var at := Vector2i(int(player.controller.x), int(player.controller.y))
	var found: MapPortal = null
	for portal: MapPortal in _hidden_portals:
		if is_instance_valid(portal) and found == null and portal.is_near(at):
			found = portal
	for portal: MapPortal in _hidden_portals:
		if is_instance_valid(portal):
			portal.set_revealed(portal == found)


## A field effect (FIELD_EFFECT; field.md "Field effects and KPQ" 1): a summon animation at a point, a screen shake,
## named objects shown or hidden, a Map/Effect.img screen, or a Sound/Field.img sound. Assumed: the sound's volume
## and delay fields are ignored.
func _show_field_effect(message: Dictionary) -> void:
	match int(message["subtype"]):
		Packet.FIELD_EFFECT_SUMMON:
			var effects: SpriteAnimationSetData = Assets.effect(SUMMON_EFFECT)
			if effects != null:
				OneShotEffect.play(
					map.get_layer(MapScene.LAYER_COUNT - 1).life,
					effects.get_animation(str(message.get("n", 0))),
					Vector2(int(message["x"]), int(message["y"])),
				)
		Packet.FIELD_EFFECT_TREMBLE:
			if camera != null:
				camera.tremble(bool(message.get("heavy", false)), int(message.get("delay_ms", 0)))
		Packet.FIELD_EFFECT_OBJECT_SHOW, Packet.FIELD_EFFECT_OBJECT_HIDE:
			var shown: bool = int(message["subtype"]) == Packet.FIELD_EFFECT_OBJECT_SHOW
			var object_name: String = str(message.get("name", ""))
			var prefix: bool = bool(message.get("prefix", false))
			for object: MapObject in map.find_children("*", "MapObject", true, false):
				var own_name: String = str(object.properties.get("name", ""))
				if (
					not own_name.is_empty()
					and (own_name == object_name or (prefix and own_name.begins_with(object_name)))
				):
					object.set_named_shown(shown)
		Packet.FIELD_EFFECT_SCREEN:
			var screens: SpriteAnimationSetData = Assets.effect(MAP_EFFECT)
			if screens != null:
				hud.play_screen_effect(screens.get_animation(str(message.get("path", ""))))
		Packet.FIELD_EFFECT_SOUND:
			# Sound/Field.img/<name>, or a full path when the name contains ".img" (audio.md 5); its volume capped at
			# 128 (100 = full), and a delay > 0 plays it that much later (field.md "Field effects" 1).
			var sound_name: String = str(message.get("name", ""))
			var shown: String = (
				sound_name.trim_prefix("Sound/").replace(".img", "")
				if sound_name.contains(".img")
				else "Field/" + sound_name
			)
			var loudness: float = mini(int(message.get("volume", FIELD_SOUND_FULL)), FIELD_SOUND_MAX) / float(
				FIELD_SOUND_FULL
			)
			var delay_ms: int = int(message.get("delay", 0))
			if delay_ms > 0:
				get_tree().create_timer(delay_ms / 1000.0).timeout.connect(
					func() -> void:
						Sfx.play(self, shown, 0, null, loudness),
				)
			else:
				Sfx.play(self, shown, 0, null, loudness)


## A scroll result (SCROLL_RESULT; items.md "Scrolling" 4-5), on arrival: the scrolling character plays
## Enchant/Success or Enchant/Failure (everyone sees it; only the local one hears it), and the local character gets
## the light-red line, naming both items when both ids are known (the 3540 form names the equip, then the scroll).
func _show_scroll_result(message: Dictionary) -> void:
	var result: int = int(message["result"])
	# Everyone in the map sees a scroll result (remote-players.md 6); only the user hears it and reads the line.
	if connection == null or int(message["character_id"]) != connection.character_id:
		var scrolled: RemoteCharacter = remote_characters.get(int(message["character_id"]))
		if scrolled != null and result != Scrolls.Result.CANNOT_USE:
			scrolled.play_scroll_result(result == Scrolls.Result.SUCCEEDED, false)
		return
	if player != null:
		player.play_scroll_result(result == Scrolls.Result.SUCCEEDED, true)
	var scroll: ItemData = Assets.item(int(message["scroll_id"]))
	var equip: ItemData = Assets.item(int(message["equip_id"]))
	var lines: Array = SCROLL_LINES.get(result, SCROLL_LINES[Scrolls.Result.CANNOT_USE])
	if scroll == null or equip == null:
		hud.chat_log.add_line(lines[1], ChatType.SYSTEM)
	elif result == Scrolls.Result.CANNOT_USE:
		hud.chat_log.add_line(lines[0] % [equip.item_name, scroll.item_name], ChatType.SYSTEM)
	else:
		hud.chat_log.add_line(lines[0] % [scroll.item_name, equip.item_name], ChatType.SYSTEM)


## The server set temporary stats (TEMPORARY_STAT_SET): each ends its remaining time from now.
func _set_temporary_stats(message: Dictionary) -> void:
	_set_stats(player_stats.temporary, message)
	# A Final Attack proc plays its Use2 and effect (audio.md 13).
	if message["regular"].has(TemporaryStats.FINAL_ATTACK) and player != null:
		player.play_final_attack_ready(int(message["regular"][TemporaryStats.FINAL_ATTACK][0]))
	# Diseases: their art, and their chat line on the local player (buffs.md 9).
	for stat: int in message["regular"]:
		if stat in DISEASE_LINES or stat == TemporaryStats.SLOW:
			var reason: int = int(message["regular"][stat][1])
			if player != null:
				player.set_disease_art(reason, true)
			if DISEASE_LINES.has(stat):
				hud.chat_log.add_line(DISEASE_LINES[stat], ChatType.GRAY)
	var lengths: Dictionary[int, int] = { }
	for stat: int in message["regular"]:
		# Diseases have no tray icon (buffs.md 9; Phase 3 audit LIF-05).
		if stat in TemporaryStats.DISEASES.values() or stat == TemporaryStats.SLOW:
			continue
		var entry: Array = message["regular"][stat]
		lengths[int(entry[1])] = maxi(int(lengths.get(int(entry[1]), TemporaryStats.NO_END)), int(entry[2]))
	for stat: int in message["indie"]:
		for reason: int in message["indie"][stat]:
			lengths[reason] = maxi(
				int(lengths.get(reason, TemporaryStats.NO_END)),
				int(message["indie"][stat][reason][2]),
			)
	hud.buff_tray.note_set(lengths)
	_on_temporary_changed()


## Stores a set packet's stats in [param temporary], each ending its remaining time from now.
func _set_stats(temporary: TemporaryStats, message: Dictionary) -> void:
	for stat: int in message["regular"]:
		var entry: Array = message["regular"][stat]
		var length: int = int(entry[2])
		temporary.set_stat(
			stat,
			int(entry[0]),
			int(entry[1]),
			TemporaryStats.NO_END if length == TemporaryStats.NO_END else time_ms + length,
			int(message["extras"].get(stat, 0)),
		)
	for stat: int in message["indie"]:
		for reason: int in message["indie"][stat]:
			var entry: Array = message["indie"][stat][reason]
			var length: int = int(entry[2])
			temporary.set_stat(
				stat,
				int(entry[0]),
				reason,
				TemporaryStats.NO_END if length == TemporaryStats.NO_END else time_ms + length - int(entry[1]),
			)


func _on_temporary_changed() -> void:
	if player != null:
		player.apply_temporary_change()
	_refresh_stat_window()


## Asks the server about expired buffs (buffs.md 12): while a stat (not a toggle) is within
## [constant BUFF_EXPIRED_MARGIN_MS] of its end, at most every [constant BUFF_EXPIRED_GAP_MS].
func _ask_buff_expired() -> void:
	if connection == null or time_ms - _buff_expired_asked_ms < BUFF_EXPIRED_GAP_MS:
		return
	if player_stats.temporary.get_expired(time_ms, BUFF_EXPIRED_MARGIN_MS).is_empty():
		return
	_buff_expired_asked_ms = time_ms
	connection.send(Packet.buff_expired())


## A mob entered the map (MOB_ENTER_FIELD): it spawns where the server says, its spawn point being its home.
func _on_mob_entered(message: Dictionary) -> void:
	var mob: Mob = Assets.instantiate_mob(int(message["template_id"]))
	if mob == null:
		push_warning("Mob %d has not been converted." % int(message["template_id"]))
		return
	var foothold: Foothold = space.get_foothold(int(message["foothold_id"]))
	get_life_container(foothold.layer if foothold != null else 0).add_child(mob)
	mob.object_id = int(message["id"])
	mob.send_message = connection.send
	# The server says separately whether this client controls it.
	mob.controlled = false
	mob.spawn(
		mob.get_template(),
		space,
		int(message["x"]),
		foothold,
		bool(message["facing_right"]),
		int(message["y"]),
		Vector2i(int(message["home_x"]), int(message["home_y"])),
		space.get_foothold(int(message["home_foothold_id"])),
	)
	add_mob(mob)
	_mobs_by_id[mob.object_id] = mob
	var parent_id: int = int(message.get("option", 0))
	if int(message["appear_type"]) == Packet.APPEAR_REGEN:
		# No live mob has a "regen" object, so a regenerating mob just fades in (mobs.md 3); −1 shows at once.
		mob.fade_in()
	elif int(message["appear_type"]) == Packet.APPEAR_REVIVED and _mobs_by_id.has(parent_id):
		mob.hold()
		(_revive_waiting.get_or_add(parent_id, []) as Array).append(mob)
	elif int(message["appear_type"]) >= 0:
		_summon(mob, int(message["appear_type"]), int(message.get("option", 0)))


## A summoned mob (appear type ≥ 0; mobs.md 3, lifecycle_mob.md): Effect/Summon.img/<type> starts option ms
## after the spawn, once, unflipped, at the spawn point and just in front of the mob (like its hit effects); the mob
## stays hidden, harmless, untargetable and still until option + the effect's "delay" ms, then shows at full
## opacity at once (with no delay it shows as the effect starts). The effect's sound (Sound/Summon.img/<type>) is
## missing for every live summon type.
func _summon(mob: Mob, effect_type: int, option: int) -> void:
	var effects: SpriteAnimationSetData = Assets.effect(SUMMON_EFFECT)
	var effect: SpriteAnimationData = effects.get_animation(str(effect_type)) if effects != null else null
	var delay: int = int(effect.properties.get("delay", 0)) if effect != null else 0
	if option + delay > 0:
		mob.hold()
	_summon_waiting.append([mob, effect, time_ms + option, time_ms + option + delay])
	_release_summons()


## Starts the summon effects and shows the summoned mobs whose time has come.
func _release_summons() -> void:
	for entry: Array in _summon_waiting.duplicate():
		var mob: Mob = entry[0] if is_instance_valid(entry[0]) else null
		if mob == null:
			_summon_waiting.erase(entry)
			continue
		if entry[1] != null and time_ms >= int(entry[2]):
			var effect: OneShotEffect = OneShotEffect.play(mob.get_parent(), entry[1], Vector2(mob.shown_position))
			if effect != null:
				effect.set_meta(LifeDrawOrder.OWNER_META, mob)
				effect.set_meta(LifeDrawOrder.SIDE_META, 1)
			entry[1] = null
		if time_ms >= int(entry[3]):
			mob.appear()
		if entry[1] == null and time_ms >= int(entry[3]):
			_summon_waiting.erase(entry)


## A drop entered the map (DROP_ENTER_FIELD): it shows in the layer and zMass of the ground it lands on, above the
## life there ([LifeDrawOrder]). A new drop's arc starts where this client shows its (dying) source mob (drops.md 5).
func _on_drop_entered(message: Dictionary) -> void:
	var source: Mob = _dying_mobs.get(int(message["source_id"]), _mobs_by_id.get(int(message["source_id"])))
	if source != null and int(message["enter_type"]) == Packet.DROP_ENTER_NEW:
		message = message.duplicate()
		message["from_x"] = source.shown_position.x
		message["from_y"] = source.shown_position.y
	var drop := DropView.new()
	drop.name = &"Drop%d" % int(message["id"])
	drop.setup(message)
	var below: Array = space.find_foothold_below(drop.landing.x, drop.landing.y - 1)
	var container: Node2D = get_life_container(below[0].layer if below[0] != null else 0)
	drop.set_meta(LifeDrawOrder.Z_MASS_META, below[0].group if below[0] != null else 0)
	container.add_child(drop)
	LifeDrawOrder.sort(container)
	drops[drop.id] = drop


## Asks the server for the first drop in the pickup box around the character's feet, at most every
## [constant PICKUP_GAP_MS] and each drop every [constant PICKUP_RETRY_MS] (0x1417FFA30). Ownership is left
## to the server.
## Portable Storage after its Yes (items.md "Portable Storage"): busy, dead or within 500 ms → SP 246; cooling down
## → SP 3999 with the time left; under its reqLevel → SP 2207; an item window open → SP 132 (chat).
func _use_portable_storage(slot: int) -> void:
	var item: ItemData = Assets.item(StorageRules.PORTABLE_STORAGE)
	if connection == null or item == null:
		return
	if not hud.exclusive_gate.can_send(player_stats.hp > 0, PORTABLE_STORAGE_GAP_MS):
		hud.show_notice(PetClient.BUSY)
		return
	var left_ms: int = hud.item_window.get_cooldown_left(item)
	if left_ms > 0:
		hud.show_notice(PORTABLE_STORAGE_COOLING % _format_wait(left_ms))
		return
	if player_stats.level < int(item.info.get("reqLevel", 0)):
		hud.show_notice(AP_RESET_LEVEL_LOW)
		return
	# Any item dialog open refuses it (chat SP 132; items.md 5 Portable Storage 2).
	if hud.is_item_dialog_open():
		hud.chat_log.add_line(BUSY_ELSEWHERE, ChatType.SYSTEM)
		return
	hud.exclusive_gate.begin(player_stats.hp > 0, PORTABLE_STORAGE_GAP_MS)
	connection.send(Packet.portable_storage(slot))


## [param ms] as the cooldown text (M: CW's time format isn't pinned): "N min" or, under a minute, "N sec".
static func _format_wait(ms: int) -> String:
	@warning_ignore("integer_division")
	var seconds: int = ceili(ms / 1000.0)
	@warning_ignore("integer_division")
	return "%d min" % ceili(seconds / 60.0) if seconds >= 60 else "%d sec" % seconds


## Logout's end: the login stage comes back on this connection at character select (login-screens.md "Logout to
## character select"), and the field goes.
func _return_to_select(world: int, last_channel: int) -> void:
	var stage: LoginStage = load(LOGIN_STAGE).instantiate() as LoginStage
	stage.connection = connection
	stage.relogin_world = world
	stage.relogin_channel = last_channel
	connection = null
	var parent: Node = get_parent()
	parent.add_child(stage)
	if get_tree().current_scene == self:
		get_tree().current_scene = stage
	queue_free()


## An effect item (ui-windows.md item keys, 501): pressing the one that is on turns it off; refused while
## transformed (the transform notice) and, silently, within 2000 ms of the last turn-on. Shown at once.
func _toggle_effect_item(item_id: int, slot: int) -> void:
	if player == null or player.refuse_while_morphed():
		return
	var now: int = Time.get_ticks_msec()
	if now - _effect_item_on_ms < EFFECT_ITEM_GAP_MS:
		return
	var shown: int = 0 if player.effect_item_id == item_id else item_id
	if shown != 0:
		_effect_item_on_ms = now
	player.set_effect_item(shown)
	send(Packet.effect_item_use(shown, slot))


## An item megaphone's line(s) (social.md "Item megaphone details"): type 15 (37 for the Double Item Megaphone),
## each with the channel badge; the server's "Name : text" gets the item's own name wrapped round the message part
## (SP 2972 "[%s] %s": "Name : [Item] text"); a press on the row shows the item.
func _show_item_megaphone(message: Dictionary) -> void:
	var type: int = ChatType.DOUBLE_ITEM_MEGAPHONE if message.get("double", false) else ChatType.ITEM_MEGAPHONE
	for line: Dictionary in message.get("lines", []):
		var text: String = str(line["text"])
		if buddy_client.is_blacklisted(text.get_slice(" : ", 0)):
			return
		var link: Dictionary = line.get("item", { })
		var item: ItemData = Assets.item(int(link.get("item_id", 0))) if not link.is_empty() else null
		var cut: int = text.find(" : ")
		var span: String = ""
		if item != null and cut >= 0:
			span = ITEM_SPAN % item.item_name
			text = text.left(cut + 3) + span + " " + text.substr(cut + 3)
		hud.chat_log.add_line(
			text,
			type,
			{ "channel": int(message["channel"]), "whisper": bool(message["whisper"]), "item": link, "span": span },
		)


## The Item Megaphone dialog for the megaphone in Cash [param slot] (modeless; social.md "Megaphones and notices"
## 1): an inventory item held on the cursor drops into its slot(s); OK sends the line(s) and links.
func _open_item_megaphone(slot: int, item_id: int) -> void:
	if is_instance_valid(_item_megaphone):
		_item_megaphone.queue_free()
	var dialog := ItemMegaphoneDialog.create(item_id in Megaphones.DOUBLE_ITEM)
	dialog.inventory = inventory
	dialog.stats = player_stats
	# Inventory items (any tab) and worn equipment drop in.
	dialog.get_held = func() -> Array:
		var held: Array = hud.item_window.get_held()
		return held if not held.is_empty() else hud.equipment_window.get_held()
	dialog.release_held = func() -> void:
		hud.item_window.release_held()
		hud.equipment_window.release_held()
	dialog.notice_wanted.connect(hud.show_notice)
	dialog.question_wanted.connect(
		func(text: String, on_yes: Callable) -> void:
			hud.ask_yes_no(text, on_yes),
	)
	dialog.confirmed.connect(
		func(lines: PackedStringArray, links: Array, whisper: bool) -> void:
			if connection == null:
				return
			# A request within 500 ms: SP 246.
			if not hud.exclusive_gate.can_send(player_stats.hp > 0, ITEM_MEGAPHONE_GAP_MS):
				hud.show_notice(PetClient.BUSY)
				return
			hud.exclusive_gate.begin(player_stats.hp > 0, ITEM_MEGAPHONE_GAP_MS)
			Sfx.play(self, "Game/UseShopItem")
			# The dialog closes when the line goes out (MEGAPHONE_SENT).
			connection.send(Packet.item_megaphone(slot, item_id, lines, links, whisper)),
	)
	hud.show_window(dialog)
	_item_megaphone = dialog


## A reset scroll: the client's checks (AP: level 10, something to reset; SP: a job skill learned), then its
## Yes / No and the request through the exclusive gate, 500 ms apart for AP and 200 ms for SP (silent; items.md
## "Special consumables" 3).
func _ask_stat_reset(slot: int, item_id: int) -> void:
	if player_stats == null or player_stats.hp <= 0:
		return
	var ap: bool = item_id == StatReset.AP_RESET
	if ap and player_stats.level < StatReset.AP_RESET_LEVEL:
		hud.show_notice(AP_RESET_LEVEL_LOW)
		return
	if not StatReset.can_use(player_stats, item_id):
		hud.show_notice(AP_RESET_NOTHING if ap else SP_RESET_NOTHING)
		return
	hud.ask_yes_no(
		AP_RESET_ASK if ap else SP_RESET_ASK,
		func() -> void:
			var gap_ms: int = AP_RESET_GAP_MS if ap else SP_RESET_GAP_MS
			if connection != null and hud.exclusive_gate.begin(player_stats.hp > 0, gap_ms):
				connection.send(Packet.stat_reset(slot, item_id)),
	)


## A weather item: refused within 2000 ms of the last weather (SP 180) and on field-limit bit 14 maps (SP 182);
## then the attached message (SP 1114; empty cancels), or "Are you sure you want to use it?" (SP 4874) for a
## template without "%s", goes with the use; a request within 500 ms of the last says SP 246, and a sent one plays
## UseShopItem (field.md "Weather" 1). The chat ban's Yes / No (SP 1338) isn't there: the clone has no chat bans.
func _ask_weather(slot: int, item_id: int) -> void:
	if Time.get_ticks_msec() - hud.weather_started_ms < WeatherItems.START_GAP_MS:
		hud.show_notice(WEATHER_RUNNING)
		return
	if hud.item_window.get_field_limit.call() & MapInfoData.FieldLimit.NO_WEATHER:
		hud.show_notice(ItemWindow.NOT_ON_THIS_MAP)
		return
	var send_use: Callable = func(text: String) -> void:
		if connection == null:
			return
		if not hud.exclusive_gate.begin(player_stats.hp > 0):
			hud.show_notice(PetClient.BUSY)
			return
		connection.send(Packet.weather_use(slot, item_id, text))
		Sfx.play(self, "Game/UseShopItem")
	var item: ItemData = Assets.item(item_id)
	if item != null and not item.message.contains("%s"):
		hud.ask_yes_no(
			WEATHER_CONFIRM,
			func() -> void:
				send_use.call(""),
		)
		return
	hud.ask_text(
		WEATHER_PROMPT,
		WeatherItems.MAX_LENGTH,
		func(text: String) -> void:
			if not text.is_empty():
				send_use.call(text),
	)


## The jump, attack or pick-up key [param id] was pressed or repeated ([param repeat]).
func _on_action_key(id: int, repeat: bool) -> void:
	if player == null:
		return
	match id:
		KeyMapData.ACTION_JUMP:
			player.press_jump()
		KeyMapData.ACTION_ATTACK:
			player.request_attack()
		KeyMapData.ACTION_PICK_UP:
			if player.controller.dead:
				# Once per press (M: CW's repeats would print it every 33 ms).
				if not repeat:
					hud.chat_log.add_line(CANT_PICK_UP_DEAD, ChatType.SYSTEM)
			elif not player.keys_blocked and not player.is_stunned() and not player.frozen_field:
				_try_pick_up()


func _try_pick_up() -> void:
	# Pickups share the client's exclusive gate (drops.md 10): none while a request is pending, and 30 ms apart.
	if not hud.exclusive_gate.can_send(player.stats.hp > 0, PICKUP_GAP_MS):
		return
	if MoveAction.get_action(player.controller.move_action) == MoveAction.DEAD:
		return
	var feet := Vector2i(int(player.controller.x), int(player.controller.y))
	var box := Rect2i(feet + PICKUP_BOX.position, PICKUP_BOX.size)
	for drop: DropView in drops.values():
		if not is_instance_valid(drop) or not drop.is_pickable() or not box.has_point(drop.get_pick_point()):
			continue
		if time_ms - int(_pickup_retry_ms.get(drop.id, time_ms)) < 0 or not _may_pick_up(drop):
			continue
		_pickup_retry_ms[drop.id] = time_ms + PICKUP_RETRY_MS
		hud.exclusive_gate.begin(player.stats.hp > 0, PICKUP_GAP_MS)
		connection.send(Packet.drop_pickup(drop.id, feet.x, feet.y))
		return


## Whether the local character may try for [param drop] (drops.md 14): no pickUpBlock item, and an owned drop only
## when it has no source or the character owns it, a party drop by the party (and the leader-loot rule); free drops
## always pass. Owner types 3-5 are 0-2 for explosive drops.
func _may_pick_up(drop: DropView) -> bool:
	if drop.meso == 0:
		var item: ItemData = Assets.item(drop.item_id)
		if item != null and int(item.info.get("pickUpBlock", 0)) != 0:
			return false
	if drop.own_type % 3 == Packet.OWN_FREE or drop.source_id == 0:
		return true
	if drop.own_type % 3 == Packet.OWN_OWNER:
		return is_own(drop.owner_id)
	# A party drop: the party's, and with Pick-Up Rights on "Party Leader" only the leader's while the leader is
	# here (drops.md 14, 17).
	var party: Dictionary = party_client.party
	if party.is_empty() or int(party["party_id"]) != drop.owner_id:
		return false
	var leader_id: int = int(party["leader_id"])
	return (
		not bool(party["leader_loot"]) or leader_id == connection.character_id or not remote_characters.has(leader_id)
	)


## Sends an inventory window's move or drop; a drop happens where the character stands.
func _on_item_move_requested(tab: int, source: int, destination: int, count: int) -> void:
	if connection == null:
		return
	var at := Vector2i.ZERO
	if player != null:
		at = Vector2i(int(player.controller.x), int(player.controller.y))
	connection.send(Packet.item_move(tab, source, destination, count, at.x, at.y))


## Drops the tombstone when the character turns dead and takes it away when it revives (a character already dead
## when the map loads gets a landed one).
func _follow_death() -> void:
	var dead: bool = player.controller.dead
	if dead and not is_instance_valid(tombstone):
		var already: bool = time_ms - _entered_ms < GameClock.TICK_MS * 2
		tombstone = Tombstone.drop(space, int(player.controller.x), int(player.controller.y), already)
		# Only a fresh death plays the sound; one already lying there on entry is silent (Phase 3 audit AUD-06).
		if not already:
			Sfx.play(self, "Game/Tombstone")
		tombstone.set_meta(LifeDrawOrder.OWNER_META, player)
		tombstone.set_meta(LifeDrawOrder.SIDE_META, -1)
		var container: Node = player.get_parent()
		container.add_child(tombstone)
		LifeDrawOrder.sort(container)
	elif not dead and is_instance_valid(tombstone):
		tombstone.queue_free()
		tombstone = null


## Shows why a transfer was refused (field.md "Portals and map transfer" 10): reason 4 in a dialog, the others
## in the chat log.
func _show_transfer_refusal(reason: int, text: String) -> void:
	match reason:
		Packet.TRANSFER_CLOSED:
			text = PORTAL_CLOSED
		Packet.TRANSFER_CANNOT_GO:
			text = CANNOT_GO_THERE
		Packet.TRANSFER_CANNOT_TELEPORT:
			hud.show_notice(CANNOT_TELEPORT)
			return
		Packet.TRANSFER_TEXT, Packet.TRANSFER_TEXT_2:
			pass
		_:
			return
	if not text.is_empty():
		hud.chat_log.add_line(text, ChatType.SYSTEM)


## Another player entering the map (field.md "Other players entering and leaving"): ignored for the local
## character or one already shown; it stands in its foothold's layer, drawn as other players are.
func _add_remote_character(info: Dictionary) -> void:
	var character_id: int = int(info.get("character_id", 0))
	if (space == null or is_own(character_id) or remote_characters.has(character_id)):
		return
	var remote_character: RemoteCharacter = RemoteCharacter.create(info, space)
	remote_characters[character_id] = remote_character
	if report_client != null:
		report_client.on_user_entered(remote_character.character_name)
	remote_character.damage_shown.connect(_show_damage)
	_refresh_party_bars()
	var container: Node2D = get_life_container(remote_character.get_layer())
	container.add_child(remote_character)
	_follow_layer(remote_character, remote_character.playback)
	LifeDrawOrder.sort(container)
	if pet_client != null:
		pet_client.show_remote(character_id, info.get("pet", { }))


## The channel window's key or the Menu's Channel entry: refused while a dialog is open, and on a map that forbids
## migration (login-and-channels.md "Channel change" 1).
func _open_channel_window() -> void:
	if hud.is_modal_open() or hud.is_npc_dialog_open() or hud.is_trade_window_open() or world_channels.is_empty():
		return
	# Modal: the channel key does nothing while it shows (ui-windows.md 77).
	if hud.channel_window != null and hud.channel_window.visible:
		return
	if _forbids_migration():
		hud.chat_log.add_line(CANNOT_ON_MAP, ChatType.SYSTEM)
		return
	var window: ChannelWindow = hud.show_channel_window(world_id, world_channels, channel)
	if not window.change_requested.is_connected(_request_channel_change):
		window.change_requested.connect(_request_channel_change)


## The client's checks before a channel change goes out, in order (login-and-channels.md "Channel change" 3): the
## exclusive gate (silent), the battle lock (not for GMs), the map's no-migrate limit. The window has closed already,
## so a refusal shows without it (ui-windows.md 77).
func _request_channel_change(target: int) -> void:
	hud.close_channel_window()
	if player == null or connection == null:
		return
	if not hud.exclusive_gate.can_send(player.stats.hp > 0, CHANNEL_GATE_MS):
		return
	var locked_ms: int = player.channel_lock_until_ms - Time.get_ticks_msec()
	if locked_ms > 0 and not player_stats.is_gm():
		hud.chat_log.add_line(IN_BATTLE % ceili(locked_ms / 1000.0), ChatType.SYSTEM)
		return
	if _forbids_migration():
		hud.chat_log.add_line(CANNOT_ON_MAP, ChatType.SYSTEM)
		return
	# Not while crafting (login-and-channels.md "Channel change" 3.5; silent, M).
	if crafting_client != null and crafting_client.is_crafting():
		return
	hud.exclusive_gate.begin(player.stats.hp > 0, CHANNEL_GATE_MS)
	connection.send(Packet.change_channel(target))


func _forbids_migration() -> bool:
	return get_field_limit() & MapInfoData.FieldLimit.NO_MIGRATE != 0


## The server's refusal of a channel change (login-and-channels.md "Channel change" 5).
func _show_channel_refusal(reason: int) -> void:
	match reason:
		Packet.CHANNEL_REFUSED_ON_MAP:
			hud.chat_log.add_line(CANNOT_ON_MAP, ChatType.SYSTEM)
		_:
			hud.chat_log.add_line(CANNOT_CHANGE_CHANNEL, ChatType.SYSTEM)


## Revive in town: the request goes out (the gate already let it) and blocks a new death dialog for a while.
func _revive_in_town() -> void:
	_revive_pending_until_ms = time_ms + REVIVE_PENDING_MS
	send(Packet.revive_in_town())


## Sends a meso drop (the window checked the foothold: decomp/spec/items.md 10).
func _on_meso_drop_requested(amount: int) -> void:
	if connection == null or player == null:
		return
	connection.send(Packet.meso_drop(amount, int(player.controller.x), int(player.controller.y)))


## Whether an NPC is under the window pixel [param at] (the world view stretches over the whole window).
func _is_npc_under(at: Vector2) -> bool:
	return _npc_under(at) != null


## The NPC under the window pixel [param at], or null (the first placed wins).
func _npc_under(at: Vector2) -> Npc:
	var window_size: Vector2 = get_tree().root.get_visible_rect().size
	var view_size: Vector2 = get_viewport().get_visible_rect().size
	return _npc_at(get_viewport().get_canvas_transform().affine_inverse() * (at * view_size / window_size))


## The NPC covering world point [param point], or null (the first placed wins).
## A double-click on a character (the local one or another player) asks for its Character Info (ui-windows.md 35;
## assumed: the box is the avatar's width around its feet and its height up).
func _check_character_double_click(point: Vector2) -> void:
	var target_id: int = 0
	var character: Node2D = _get_character_at(point, true)
	if character != null:
		target_id = int(character.get(&"character_id")) if character != player else connection.character_id
	# A pet opens its owner's info with the pet panel (pets.md "The pet panel").
	var pet_owner: int = pet_client.get_owner_at(point) if character == null and pet_client != null else 0
	if pet_owner != 0:
		target_id = pet_owner
	var now: int = Time.get_ticks_msec()
	if target_id != 0 and target_id == _character_click_id and now - _character_click_ms < DOUBLE_CLICK_MS:
		connection.send(Packet.character_info_request(target_id, pet_owner != 0))
		_character_click_id = 0
		return
	_character_click_id = target_id
	_character_click_ms = now


## Shows, replaces or (an empty [param balloon]) removes the room balloon over character [param character_id].
func _set_room_balloon(character_id: int, balloon: Dictionary) -> void:
	var old: RoomBalloon = _room_balloons.get(character_id)
	if is_instance_valid(old):
		old.queue_free()
	_room_balloons.erase(character_id)
	if balloon.is_empty():
		return
	var holder: Node2D = get_character(character_id)
	if holder == null:
		return
	var node := RoomBalloon.new(balloon)
	holder.add_child(node)
	_room_balloons[character_id] = node


## A press on a balloon (field coordinates): a game room asks to enter (the password for a private one), an open shop
## too. True when a balloon took it.
func _click_room_balloon(point: Vector2) -> bool:
	for character_id: int in _room_balloons:
		var node: RoomBalloon = _room_balloons[character_id]
		if not is_instance_valid(node) or not node.is_clickable() or character_id == connection.character_id:
			continue
		var holder: Node2D = node.get_parent()
		if not node.get_click_rect().has_point(point - holder.position):
			continue
		if player_stats.hp <= 0:
			return true
		if node.is_shop():
			player_shop_client.enter(node.balloon)
		else:
			mini_room_client.enter(node.balloon)
		return true
	return false


## The character (another player, or the local one when [param with_self]) whose box holds [param point], or null.
func _get_character_at(point: Vector2, with_self: bool) -> Node2D:
	var candidates: Array[Node2D] = []
	candidates.append_array(remote_characters.values())
	if player != null and with_self:
		candidates.append(player)
	for character: Node2D in candidates:
		var avatar: Avatar = character.get(&"avatar")
		var height: float = float(avatar.get_height()) if avatar != null else 60.0
		if Rect2(
			character.position + Vector2(-CHARACTER_CLICK_HALF_WIDTH, -height),
			Vector2(CHARACTER_CLICK_HALF_WIDTH * 2.0, height),
		).has_point(point):
			return character
	return null


## A right-click on another character opens the user menu (ui.md 30): Info, Save, Trade, Whisper, MapleChat,
## Friend, Party (when not in a party or its leader), Blacklist, Claim. Yourself opens nothing.
func _open_user_menu(point: Vector2) -> void:
	var character: Node2D = _get_character_at(point, false)
	if character == null:
		return
	hud.show_user_menu(
		_get_user_menu_items(int(character.get(&"character_id")), str(character.get(&"character_name"))),
		_get_world_transform() * point,
	)


## The user menu's entries (ui.md 30) for [param target_name] ([param target_id] its character, 0 when it isn't in
## the map: Info and Trade then look it up by name when used).
func _get_user_menu_items(target_id: int, target_name: String) -> Array[Array]:
	var find_id: Callable = func() -> int:
		if target_id != 0:
			return target_id
		var found: RemoteCharacter = find_remote_by_name(target_name)
		return found.character_id if found != null else 0
	var items: Array[Array] = [
		[
			"BtInfo",
			func() -> void:
				if find_id.call() != 0:
					connection.send(Packet.character_info_request(find_id.call())),
		],
		[
			"BtSave",
			func() -> void:
				DisplayServer.clipboard_set(target_name),
		],
		[
			"BtTrade",
			func() -> void:
				if find_id.call() != 0:
					trade_client.request(find_id.call()),
		],
		[
			"BtWhisper",
			func() -> void:
				whisper_client.choose(target_name),
		],
		[
			"BtMapleChat",
			func() -> void:
				maple_chat_client.invite_name(target_name),
		],
		[
			"BtFriend",
			func() -> void:
				if not buddy_client.find_entry(target_name).is_empty():
					hud.show_notice(ALREADY_BUDDY)
				else:
					hud.open_buddy_add(target_name),
		],
	]
	if not party_client.is_in_party() or party_client.is_leader():
		items.append(
			[
				"BtParty",
				func() -> void:
					party_client.invite(target_name),
			]
		)
	items.append(
		[
			"BtBlackList",
			func() -> void:
				hud.open_blacklist_add(target_name),
		]
	)
	items.append(
		[
			"BtClaim",
			func() -> void:
				report_client.open(hud.chat_log.records, target_name),
		]
	)
	return items


## Citizenship effects 83 / 84 (characters.md "Citizenship" 4): BasicEff's CitizenshipGet / CitizenshipGradeUp with
## their sounds at the character; a contribution gain also shows "You have gained %s Contribution (+%d)" (type 6).
func _show_citizenship_effect(message: Dictionary) -> void:
	var grade_up: bool = int(message["type"]) == Packet.USER_EFFECT_CITIZENSHIP_GRADE_UP
	if player != null:
		player.play_basic_effect(
			"CitizenshipGradeUp" if grade_up else "CitizenshipGet",
			"Game/CitizenshipGradeUp" if grade_up else "Game/CitizenshipGet",
		)
	var amount: int = int(message.get("amount", 0))
	if not grade_up and amount > 0:
		hud.chat_log.add_line(
			CONTRIBUTION_LINE % [Citizenship.TOWN_NAMES.get(int(message.get("town", 0)), ""), amount],
			ChatType.GRAY,
		)


## A fame result (characters.md "Fame" 5): chat lines (type 11); a success or "today" blocks the buttons until the
## next stage change, and a success shows the new fame in an open info window of that character.
func _show_fame_result(message: Dictionary) -> void:
	var name_text: String = str(message.get("name", ""))
	var up: bool = bool(message.get("up", true))
	var text: String = FAME_ERROR
	match int(message["result"]):
		Packet.FAME_RESULT_GIVEN:
			text = (FAME_RAISED if up else FAME_DROPPED) % name_text
			_fame_blocked = true
			hud.update_character_info_fame(int(message.get("character_id", 0)), int(message.get("fame", 0)))
		Packet.FAME_RESULT_BAD_NAME:
			text = FAME_BAD_NAME
		Packet.FAME_RESULT_LOW_LEVEL:
			text = FAME_LOW_LEVEL % Fame.MIN_LEVEL
		Packet.FAME_RESULT_TODAY:
			text = FAME_TODAY
			_fame_blocked = true
		Packet.FAME_RESULT_THIS_MONTH:
			text = FAME_THIS_MONTH
		Packet.FAME_RESULT_RECEIVED:
			text = (FAME_WAS_RAISED if up else FAME_WAS_DROPPED) % [name_text, player_stats.character_name]
	hud.chat_log.add_line(text, ChatType.SYSTEM)
	hud.set_fame_blocked(_fame_blocked)


func _npc_at(point: Vector2) -> Npc:
	for npc: Npc in npcs:
		if is_instance_valid(npc) and npc.covers(point):
			return npc
	return null


## A click on [param npc] (npcs.md "Talking" 1-2): within reach ((int) distance < [constant NPC_CLICK_RANGE]),
## not during an attack or skill, at most every [constant NPC_CLICK_GAP_MS] (counted from the last click that
## talked). Out of reach nothing shows.
func _click_npc(npc: Npc) -> void:
	if player == null or player.avatar.is_playing_once() or time_ms - _npc_click_ms < NPC_CLICK_GAP_MS:
		return
	var at := Vector2(player.controller.x, player.controller.y)
	if int(at.distance_to(npc.position)) >= NPC_CLICK_RANGE:
		return
	if _talk_to(npc):
		_npc_click_ms = time_ms


## The NPC Chat key (npcs.md "Talking" 1): the nearest NPC within [constant NPC_KEY_RANGE], not while an attack or
## skill animation plays (climbing is fine), at most every [constant NPC_KEY_GAP_MS], and not while an exclusive
## request is pending.
func _talk_to_nearest_npc() -> void:
	if (
		player == null or player.avatar.is_playing_once()
		or time_ms - _npc_key_ms < NPC_KEY_GAP_MS or hud.exclusive_gate.pending
	):
		return
	if hud.status_bar != null and hud.status_bar.is_capturing_keys():
		return
	var at := Vector2(player.controller.x, player.controller.y)
	var nearest: Npc = null
	for npc: Npc in npcs:
		if not is_instance_valid(npc) or not npc.visible or npc.spawn_hidden:
			continue
		if nearest == null or at.distance_to(npc.position) < at.distance_to(nearest.position):
			nearest = npc
	if (
		nearest != null
		and Vector2(player.controller.x, player.controller.y).distance_to(nearest.position) <= NPC_KEY_RANGE
		and _talk_to(nearest)
	):
		_npc_key_ms = time_ms


## Asks the server to talk to [param npc] (no dialog open); false when it wasn't asked. No dead check: the click path
## has none in CW, and the server refuses a dead character (npcs.md "Talking" 1).
func _talk_to(npc: Npc) -> bool:
	if player == null or connection == null or hud.is_npc_dialog_open():
		return false
	# A crafting tool opens the Crafting Journal on its tab; no NPC talk is sent (ui-windows.md 84).
	if crafting_client != null and crafting_client.open_tool(npc.template_id):
		return true
	# An NPC with quests opens its quest menu first (quests.md "Dialog flow").
	_refresh_quest_context()
	if not quest_dialogs.talk(npc.template_id):
		# A shop waits for the general battle lock (login-and-channels.md "Channel change"; audit P56-09).
		if ShopTableData.is_shop(npc.template_id) and is_battle_locked():
			return true
		connection.send(Packet.npc_talk(npc.template_id, int(player.controller.x), int(player.controller.y)))
	return true


## Whether the general battle lock holds (a recent attack or hit; not for GMs), telling the player how long
## ("You can't do that during battle…"): it keeps shops and the Cash Shop closed.
func is_battle_locked() -> bool:
	if player == null or player_stats.is_gm():
		return false
	var locked_ms: int = player.battle_lock_until_ms - Time.get_ticks_msec()
	if locked_ms <= 0:
		return false
	hud.chat_log.add_line(IN_BATTLE % ceili(locked_ms / 1000.0), ChatType.SYSTEM)
	return true


## The other characters for the minimap: the party leader, party members and online buddies classed (that priority),
## the rest "another".
func _get_minimap_others() -> Array:
	var party_ids: Dictionary[int, bool] = { }
	var leader_id: int = 0
	if party_client != null and party_client.is_in_party():
		leader_id = int(party_client.party.get("leader_id", 0))
		for member: Variant in party_client.get_members():
			party_ids[int((member as Dictionary)["character_id"])] = true
	var buddy_ids: Dictionary[int, bool] = { }
	if buddy_client != null:
		for entry: Dictionary in buddy_client.entries:
			if buddy_client.is_online(entry):
				buddy_ids[int(entry["id"])] = true
	var others: Array = []
	for character_id: int in remote_characters:
		var remote_character: RemoteCharacter = remote_characters[character_id]
		var marker: String = MinimapWindow.OTHER_MARKER
		if character_id == leader_id:
			marker = "partymaster"
		elif party_ids.has(character_id):
			marker = "party"
		elif buddy_ids.has(character_id):
			marker = "friend"
		others.append([marker, Vector2i(int(remote_character.playback.x), int(remote_character.playback.y))])
	return others


func get_own_character_id() -> int:
	return connection.character_id if connection != null else 0


## Sends [param message] to the server (nothing without a connection).
func send(message: Dictionary) -> void:
	if connection != null:
		connection.send(message)


## Whether [param character_id] is the local character's (false without a connection).
func is_own(character_id: int) -> bool:
	return connection != null and character_id == connection.character_id


## The local character when [param character_id] is its id, else the other player with that id in the map (null
## when there is none).
func get_character(character_id: int) -> CharacterView:
	if is_own(character_id):
		return player
	return remote_characters.get(character_id)


## The other player in the map named [param character_name] (any case), or null.
func find_remote_by_name(character_name: String) -> RemoteCharacter:
	for remote_character: RemoteCharacter in remote_characters.values():
		if remote_character.character_name.nocasecmp_to(character_name) == 0:
			return remote_character
	return null


## The current map's field limit flags ([member MapInfoData.field_limit]; 0 before a map loads or without info).
func get_field_limit() -> int:
	return data.info.field_limit if data != null and data.info != null else 0


## Plays the map's BGM, looping; the same track goes on uninterrupted (assumed; BGM switching isn't specced,
## re-gaps.md A3).
func _play_bgm(bgm_name: String) -> void:
	bgm.play(bgm_name)


## Hooks the quest dialogs up to the HUD's NPC dialog and the server.
func _set_up_quest_dialogs() -> void:
	quest_dialogs.quests = quests
	quest_dialogs.show_dialog = func(npc_id: int, type: int, text: String, extra: Dictionary, on_answer: Callable) -> void:
		var dialog := NpcDialog.create(npc_id, type, text, extra, _get_dialog_context())
		hud.show_npc_dialog(dialog, on_answer)
	quest_dialogs.send = send
	quest_dialogs.get_position = func() -> Vector2i:
		return Vector2i(int(player.controller.x), int(player.controller.y)) if player != null else Vector2i.ZERO
	quest_dialogs.talk_to_script = func(npc_id: int) -> void:
		if connection != null and player != null:
			connection.send(Packet.npc_talk(npc_id, int(player.controller.x), int(player.controller.y)))


## The dialog text's substitutions: the character's name, item counts and quest progress ("#a").
func _get_dialog_context() -> Dictionary:
	return {
		"name": player.stats.character_name if player != null else "",
		"count": _count_item,
		"quest_progress": func(quest_id: int, entry: int) -> String:
			var quest: QuestData = Assets.quest(quest_id)
			var targets: Array[Dictionary] = QuestData.get_entries(quest.complete_check, "mob") if quest != null else []
			if entry >= targets.size():
				return ""
			var killed: int = QuestRecords.get_mob_count(quests.records.started.get(quest_id, ""), entry)
			return "%d / %d" % [killed, int(targets[entry].get("count", 1))],
	}


## Shows the server's script dialog; the answer goes back to the script. Types 67-71 are the citizenship contract,
## 72 its result.
func _show_npc_dialog(message: Dictionary) -> void:
	var type: int = int(message["type"])
	if type >= Citizenship.CONTRACT_OATH and type <= Citizenship.CONTRACT_GRADE_UPDATE:
		_show_contract(message)
		return
	if type == NpcDialogs.STYLE_CHOICE or type == NpcDialogs.STYLE_RESULT:
		_show_beauty_dialog(message)
		return
	if type == NpcDialogs.CONTRACT_RESULT:
		if is_instance_valid(_contract):
			_contract.show_result(bool(message.get("success", false)))
		return
	var dialog := NpcDialog.create(
		int(message["npc_id"]),
		int(message["type"]),
		String(message["text"]),
		message,
		_get_dialog_context(),
	)
	hud.show_npc_dialog(
		dialog,
		func(answered_type: int, answer: Variant) -> void:
			send(Packet.npc_dialog_reply(answered_type, answer)),
	)


## The salon's style choice or its result (items.md "Beauty" 3): the answer goes back to the script.
func _show_beauty_dialog(message: Dictionary) -> void:
	var type: int = int(message["type"])
	var reply: Callable = func(value: Variant) -> void:
		send(Packet.npc_dialog_reply(type, value))
	if type == NpcDialogs.STYLE_CHOICE:
		var dialog := BeautyChoiceDialog.create(
			int(message["npc_id"]),
			str(message["text"]),
			str(message.get("kind", "")),
			message.get("styles", []),
			player.look if player != null else [],
		)
		dialog.answered.connect(reply)
		hud.show_dialog(dialog)
	else:
		var result := BeautyResultDialog.create(
			int(message["npc_id"]),
			str(message["text"]),
			message.get("before", []),
			message.get("after", []),
		)
		result.answered.connect(
			func(_confirmed: bool) -> void:
				reply.call(1),
		)
		hud.show_dialog(result)


## A direct cosmetic coupon's preview: the look before and with the coupon's style, then [param use] on Confirm.
func _show_cosmetic_preview(item_id: int, use: Callable) -> void:
	var item: ItemData = Assets.item(item_id)
	if player == null or item == null:
		return
	var style: int = int(item.spec.get("cosmetic", 0))
	@warning_ignore("integer_division")
	var kind: String = Beauty.HAIR if style / 10000 == 3 else Beauty.FACE
	var preview := BeautyResultDialog.create(
		0,
		COSMETIC_QUESTION % item.item_name,
		player.look,
		Beauty.swap_look(player.look, kind, style),
		true,
	)
	preview.answered.connect(
		func(confirmed: bool) -> void:
			if confirmed:
				use.call(),
	)
	hud.show_dialog(preview)


func _show_contract(message: Dictionary) -> void:
	var type: int = int(message["type"])
	_contract = CitizenshipContractWindow.create(type)
	_contract.town = int(message.get("town", 0))
	_contract.old_town = int(message.get("old_town", 0))
	_contract.grade = int(message.get("grade", 0))
	_contract.fee = int(message.get("fee", 0))
	var clerk: NpcData = Assets.npc(int(message["npc_id"]))
	_contract.clerk_name = clerk.npc_name if clerk != null else ""
	_contract.answered.connect(
		func(accepted: bool) -> void:
			send(Packet.npc_dialog_reply(type, 1 if accepted else 0)),
	)
	hud.show_dialog(_contract)


## The held counts of every item in [param tab]'s changed [param slots], before and after the change.
func _count_touched(tab: int, slots: Dictionary) -> Dictionary[int, int]:
	var held: Dictionary[int, int] = { }
	var tab_slots: Dictionary = inventory.get(tab, { })
	for slot: Variant in slots:
		for entry: Variant in [tab_slots.get(slot), slots[slot]]:
			if entry is Array and not (entry as Array).is_empty() and int(entry[0]) != 0:
				held[int(entry[0])] = _count_item(int(entry[0]))
	return held


## The item quest notices (quests.md "Quest progress notice" 1): for each started quest whose complete check needs
## a changed item, when its count changed and was below the need before.
func _show_item_progress(held_before: Dictionary[int, int]) -> void:
	for item_id: int in held_before:
		var now_held: int = _count_item(item_id)
		var before: int = held_before[item_id]
		if now_held == before:
			continue
		for quest_id: int in quests.records.started:
			var quest: QuestData = Assets.quest(quest_id)
			if quest == null or int(quest.info.get("disableScreenMessage", 0)) != 0:
				continue
			for entry: Dictionary in QuestData.get_entries(quest.complete_check, "item"):
				var needed: int = int(entry.get("count", 0))
				if int(entry.get("id", 0)) == item_id and needed > 0 and before < needed:
					hud.quest_notices.show_item(quest_id, item_id, now_held, needed)


## The mob quest notices (quests.md "Quest progress notice" 2): each mob entry of the quest's complete check whose
## count changed (or had none before), when the new count and the need aren't 0.
func _show_mob_progress(quest_id: int, old_progress: Variant, progress: String) -> void:
	var quest: QuestData = Assets.quest(quest_id)
	if quest == null or int(quest.info.get("disableScreenMessage", 0)) != 0:
		return
	var targets: Array[Dictionary] = QuestData.get_entries(quest.complete_check, "mob")
	for index: int in targets.size():
		var count: int = QuestRecords.get_mob_count(progress, index)
		var needed: int = int(targets[index].get("count", 0))
		var had: bool = old_progress != null and str(old_progress).length() >= (index + 1) * 3
		if count == 0 or needed == 0 or (had and QuestRecords.get_mob_count(str(old_progress), index) == count):
			continue
		hud.quest_notices.show_mob(quest_id, index, int(targets[index].get("id", 0)), count, needed)


## How many of [param item_id] the character holds ("#c").
func _count_item(item_id: int) -> int:
	var held: int = 0
	for entry: Variant in inventory.get(ItemData.get_tab(item_id), { }).values():
		if entry is Array and int(entry[0]) == item_id:
			held += int(entry[1])
	return held


## Takes the server's key settings. The first time, the scene's debug [member player_skill_keys] are bound on top
## in the active preset (and sent to the server like any key change).
func _apply_key_map(message: Dictionary) -> void:
	var settings: KeySettingsData = KeySettingsData.from_data(message["settings"])
	if not _debug_keys_sent and not player_skill_keys.is_empty():
		_debug_keys_sent = true
		var changes: Dictionary = { }
		for key: Key in player_skill_keys:
			for scan: int in ScanCodes.KEYS:
				if ScanCodes.KEYS[scan][0] == key and ScanCodes.KEYS[scan][1] == KEY_LOCATION_UNSPECIFIED:
					changes[scan] = [KeyMapData.Type.SKILL, player_skill_keys[key]]
					settings.get_active().bindings[scan] = changes[scan]
		send(Packet.change_key_map(settings.active, changes))
	hud.key_router.settings = settings
	if hud.equipment_window != null:
		hud.equipment_window.pet_potions = settings.pet_potions.duplicate()
		hud.equipment_window.refresh()


## A clock message (decomp/spec/field.md "Clocks"): a type-2 timer, or the time for the map clock (type 1 makes
## nothing on a map without one).
func _on_clock(message: Dictionary) -> void:
	match int(message["type"]):
		Packet.CLOCK_TIMER:
			hud.show_field_timer(
				int(message["seconds"]),
				func() -> int:
					return time_ms,
			)
		Packet.CLOCK_TIME_OF_DAY:
			if _map_clock != null:
				_map_clock.set_time(int(message["hour"]), int(message["minute"]), int(message["second"]))


## A reactor entered: it shows in the layer and zMass of the foothold whose midpoint is nearest it (map-rendering
## z rules; footholds shorter than 8 px are skipped).
func _on_reactor_entered(message: Dictionary) -> void:
	var template: ReactorTemplate = ReactorTemplate.load_template(int(message["template_id"]))
	if template == null:
		return
	var at := Vector2i(int(message["x"]), int(message["y"]))
	var nearest: Foothold = null
	var best: float = INF
	for foothold: Foothold in space.footholds.values():
		if foothold.length < MIN_REACTOR_FOOTHOLD:
			continue
		var distance: float = Vector2(at).distance_squared_to(
			Vector2(foothold.x1 + foothold.x2, foothold.y1 + foothold.y2) / 2.0
		)
		if distance < best:
			best = distance
			nearest = foothold
	var view := ReactorView.new()
	view.object_id = int(message["object_id"])
	view.set_meta(LifeDrawOrder.Z_MASS_META, nearest.group if nearest != null else 0)
	get_life_container(nearest.layer if nearest != null else 0).add_child(view)
	view.enter(template, at, int(message["state"]), bool(message["flipped"]), time_ms)
	reactors[view.object_id] = view
	view.tree_exiting.connect(
		func() -> void:
			if reactors.get(view.object_id) == view:
				reactors.erase(view.object_id),
	)


## An attack the character played may hit reactors (field.md "Reactors" 2, 3): a basic melee swing that hit no mob
## hits one reactor its range overlaps; an attack skill hits every reactor whose widened box holds the character.
func _on_swung(swing: CharacterAttack.Swing) -> void:
	if player == null or connection == null or reactors.is_empty():
		return
	var facing_left: bool = MoveAction.is_facing_left(player.controller.move_action)
	var option: int = (int(player.controller.foothold != null) << 1) | int(facing_left)
	var user := Vector2i(int(player.controller.x), int(player.controller.y))
	if swing.skill == null:
		if swing.magic or not swing.shots.is_empty() or not swing.targets.is_empty() or not swing.area.has_area():
			return
		var hit: ReactorView = _pick_reactor(swing.area, facing_left, user.x)
		if hit != null:
			_hit_reactor(hit, option, swing.hit_ms, 0, facing_left)
		return
	var type: int = int(swing.skill.info.get("type", 0))
	var damage: int = swing.skill.get_value(swing.skill_level, "damage") if swing.skill_level > 0 else 2
	if type < 1 or type > 4 or damage < 2:
		return
	for view: ReactorView in reactors.values():
		if not view.can_be_hit(time_ms):
			continue
		var box: Rect2i = view.get_box()
		var widened := Rect2i(box.position - SKILL_REACH, box.size + SKILL_REACH * 2)
		if widened.has_point(user):
			_hit_reactor(view, option, SKILL_HIT_DELAY_MS, swing.skill.id, facing_left)


## The reactor a basic swing over [param area] hits: of the ready ones it strictly overlaps, facing right the first
## whose center is at or right of the character, else the last.
func _pick_reactor(area: Rect2i, facing_left: bool, user_x: int) -> ReactorView:
	var last: ReactorView = null
	for view: ReactorView in reactors.values():
		if not view.can_be_hit(time_ms):
			continue
		var box: Rect2i = view.get_box()
		var overlap: bool = (
			maxi(box.position.x, area.position.x) < mini(box.end.x, area.end.x)
			and maxi(box.position.y, area.position.y) < mini(box.end.y, area.end.y)
		)
		if not overlap:
			continue
		@warning_ignore("integer_division")
		if not facing_left and box.position.x + box.size.x / 2 >= user_x:
			return view
		last = view
	return last


func _hit_reactor(view: ReactorView, option: int, delay_ms: int, skill_id: int, facing_left: bool) -> void:
	connection.send(Packet.reactor_hit(view.object_id, option, delay_ms, skill_id))
	view.predict_hit(view.template.get_fired_event(view.state, facing_left, option & 2 != 0), delay_ms, time_ms)


## The map's bounds: its view range where set, else its footholds' extent.
func _get_map_bounds() -> Rect2i:
	var low := Vector2i(1 << 30, 1 << 30)
	var high := Vector2i(-(1 << 30), -(1 << 30))
	for foothold: Foothold in space.footholds.values():
		low = Vector2i(mini(low.x, mini(foothold.x1, foothold.x2)), mini(low.y, mini(foothold.y1, foothold.y2)))
		high = Vector2i(maxi(high.x, maxi(foothold.x1, foothold.x2)), maxi(high.y, maxi(foothold.y1, foothold.y2)))
	var info: MapInfoData = data.info
	if info != null:
		var edges: int = info.view_range_edges
		if edges & MapInfoData.ViewRangeEdge.LEFT:
			low.x = info.view_range_left
		if edges & MapInfoData.ViewRangeEdge.TOP:
			low.y = info.view_range_top
		if edges & MapInfoData.ViewRangeEdge.RIGHT:
			high.x = info.view_range_right
		if edges & MapInfoData.ViewRangeEdge.BOTTOM:
			high.y = info.view_range_bottom
	return Rect2i(low, (high - low).max(Vector2i.ONE))


## The field limits that act on entering: close every window, open the minimap in full.
func _apply_entry_limits() -> void:
	var limit: int = get_field_limit()
	if limit & MapInfoData.FieldLimit.CLOSE_WINDOWS:
		hud.close_all_windows()
	if limit & MapInfoData.FieldLimit.EXPAND_MINIMAP and hud.minimap != null:
		hud.minimap.set_state(MinimapWindow.State.MAX)


## The quest checks' view of the character: its level, job, items, skills and the time.
func _refresh_quest_context() -> void:
	if player_stats == null:
		return
	var context: QuestChecks.Context = quests.context
	var citizenship: String = quests.records.ex.get(Citizenship.RECORD, "")
	context.citizenship_town = Citizenship.get_active_town(citizenship)
	context.citizenship_grade = Citizenship.get_active_grade(citizenship)
	context.level = player_stats.level
	context.fame = player_stats.fame
	context.gender = player_stats.gender
	context.job = player_stats.job
	context.get_skill_level = func(skill_id: int) -> int:
		return int(player_stats.skills.get(skill_id, 0))
	context.count_item = func(item_id: int) -> int:
		var total: int = 0
		var slots: Dictionary = inventory.get(ItemData.get_tab(item_id), { })
		for slot: int in slots:
			if slot > 0 and int(slots[slot][0]) == item_id:
				total += int(slots[slot][1])
		return total
	context.now = int(Time.get_unix_time_from_system())
	# An instanced map counts as its template for quest map checks (field.md "Ships and instanced maps" 1).
	context.map_id = Assets.get_map_template(map_id)


## Applies one quest record update: the records, the complete checks, the NPC icons and the quest helper.
func _apply_quest_record(message: Dictionary) -> void:
	_refresh_quest_context()
	var quest_id: int = int(message["quest_id"])
	var old_progress: Variant = quests.records.started.get(quest_id)
	quests.apply_record(quest_id, int(message["state"]) as QuestRecords.State, message["value"])
	if int(message["state"]) == QuestRecords.State.STARTED:
		_show_mob_progress(quest_id, old_progress, str(message["value"]))
	_update_quest_icons()
	if hud.quest_helper != null:
		hud.quest_helper.on_record(int(message["quest_id"]), int(message["state"]) as QuestRecords.State)


## Applies the record updates held back outside towns, in arrival order.
func _flush_quest_records() -> void:
	_records_flushed_ms = time_ms
	var waiting: Array[Dictionary] = _deferred_records
	_deferred_records = []
	for message: Dictionary in waiting:
		_apply_quest_record(message)


## Re-runs the started quests' complete checks (items or stats changed) and the NPC icons.
func _refresh_quests() -> void:
	_refresh_quest_context()
	quests.refresh_completable()
	_update_quest_icons()
	_run_auto_start()


## autoStart quests that became startable (quests.md 14): autoAccept ones start with no dialog, the others get the
## gray "A quest has arrived!" line (SP 2801) and the QuestAlert sound (the head bulb is for selfStart quests).
func _run_auto_start() -> void:
	var found: Dictionary = quests.take_auto_start(Time.get_ticks_msec())
	for quest_id: int in found["accept"]:
		if connection != null and player != null:
			var quest: QuestData = Assets.quest(quest_id)
			var action: int = (
				Packet.QUEST_START_SCRIPT if quest != null and quest.start_check.has("startscript") else Packet.QUEST_START
			)
			connection.send(
				Packet.quest_action(action, quest_id, 0, int(player.controller.x), int(player.controller.y))
			)
	if not (found["announce"] as Array).is_empty():
		hud.chat_log.add_line(QUEST_ARRIVED, ChatType.GRAY)
		Sfx.play(self, "Game/QuestAlert")


func _on_controller_mode(_on: bool) -> void:
	quests.update_npc_icons(npcs)


func _update_quest_icons() -> void:
	quests.update_npc_icons(npcs)
	if hud.quest_window != null and hud.quest_window.visible:
		hud.quest_window.refresh()
	if hud.quest_helper != null:
		hud.quest_helper.expire(Time.get_ticks_msec())
		hud.quest_helper.refresh()
	# The head bulb: while a selfStart quest can start, except on "No Quest Alert" maps.
	if player != null:
		var limit: int = get_field_limit()
		player.set_quest_bulb(
			not quests.get_self_start_quests().is_empty() and not limit & MapInfoData.FieldLimit.NO_QUEST_ALERT
		)
	if hud.minimap != null:
		hud.minimap.refresh_npc_markers()


## A started quest just became completable: the fading "Quest Complete!" notice (quests.md 16).
func _on_quest_completable(quest_id: int) -> void:
	var quest: QuestData = Assets.quest(quest_id)
	hud.show_quest_complete(quest.quest_name if quest != null else "")


## Opens an NPC's shop (SHOP_OPEN): its window's requests go to the server, Exit closes it there too.
func _open_shop(message: Dictionary) -> void:
	var open := hud.trade_window as ShopWindow
	if open != null and open.npc_id == int(message["npc_id"]):
		open.set_lists(message["goods"], message.get("buy_back", []))
		return
	var shop: ShopWindow = ShopWindow.create()
	shop.npc_id = int(message["npc_id"])
	shop.goods = message["goods"]
	shop.buy_back = message.get("buy_back", [])
	shop.town_background = int(message.get("town_background", 0))
	shop.inventory = inventory
	shop.stats = player_stats
	shop.avatar_parts = player.avatar.parts if player != null else []
	shop.buy_requested.connect(
		func(index: int, item_id: int, quantity: int) -> void:
			connection.send(Packet.shop_buy(index, item_id, quantity)),
	)
	shop.sell_requested.connect(
		func(tab: int, slot: int, item_id: int, quantity: int) -> void:
			connection.send(Packet.shop_sell(tab, slot, item_id, quantity)),
	)
	shop.recharge_requested.connect(
		func(slot: int) -> void:
			connection.send(Packet.shop_recharge(slot)),
	)
	shop.buy_back_requested.connect(
		func(index: int) -> void:
			connection.send(Packet.shop_buy_back(index)),
	)
	shop.close_requested.connect(
		func() -> void:
			connection.send(Packet.shop_close())
			hud.close_trade_window(),
	)
	hud.show_trade_window(shop)


## Opens storage (STORAGE_RESULT "open"): its window's requests go to the server, Exit closes it there too.
func _open_storage(message: Dictionary) -> void:
	var storage: StorageWindow = StorageWindow.create()
	storage.citizenship = quests.records.ex.get(Citizenship.RECORD, "")
	storage.inventory = inventory
	storage.stats = player_stats
	storage.avatar_parts = player.avatar.parts if player != null else []
	storage.set_contents(message)
	storage.get_requested.connect(
		func(tab: int, index: int, quantity: int) -> void:
			connection.send(Packet.storage_get(tab, index, quantity)),
	)
	storage.put_requested.connect(
		func(tab: int, slot: int, item_id: int, quantity: int) -> void:
			connection.send(Packet.storage_put(tab, slot, item_id, quantity)),
	)
	storage.sort_requested.connect(
		func() -> void:
			connection.send(Packet.storage_sort()),
	)
	storage.mesos_requested.connect(
		func(amount: int) -> void:
			connection.send(Packet.storage_mesos(amount)),
	)
	var close: Callable = func() -> void:
		connection.send(Packet.storage_close())
		hud.close_trade_window()
	# Portable Storage asks first (SP 6263; Cancel keeps it open).
	storage.close_requested.connect(
		func() -> void:
			if storage.npc_id == StorageRules.PORTABLE_STORAGE_NPC:
				hud.ask_yes_no(PORTABLE_STORAGE_CLOSE, close)
			else:
				close.call(),
	)
	hud.show_trade_window(storage)


func _refresh_trade_window() -> void:
	if hud.is_trade_window_open():
		hud.trade_window.call(&"refresh")


## Shows the skills and SP again in the skill window.
func _refresh_skill_window() -> void:
	if hud.skill_window != null:
		hud.skill_window.refresh()


## Shows the stats again in the stat window.
func _refresh_stat_window() -> void:
	if hud.stat_window != null:
		hud.stat_window.refresh()


## Sends a line typed in the chat input as map chat.
func _on_chat_submitted(text: String) -> void:
	send(Packet.chat(text))
	# The line may be a command for the pet (it's still sent as chat; pets.md "Speech and actions" 1).
	if pet_client != null:
		pet_client.try_command(text)


## A megaphone line's sender and words ("Name : text").
static func _megaphone_sender(message: Dictionary) -> String:
	return str(message["text"]).get_slice(" : ", 0)


static func _megaphone_said(message: Dictionary) -> String:
	var text: String = str(message["text"])
	var cut: int = text.find(" : ")
	return text.substr(cut + 3) if cut >= 0 else text


## The client's own commands: /help (GM commands too for admins) and /trade <name> (a player on this map).
func _run_command(line: String) -> bool:
	var words: PackedStringArray = line.strip_edges().split(" ", false, 1)
	var rest: String = words[1].strip_edges() if words.size() > 1 else ""
	match words[0].to_lower():
		"/help":
			var gm: bool = dev_tools != null and dev_tools.admin
			hud.chat_log.add_line("Commands:", ChatType.SYSTEM)
			for entry: Array in ChatCommands.COMMANDS:
				if gm or not bool(entry[3]):
					hud.chat_log.add_line(
						"%s%s - %s" % ["[GM] " if bool(entry[3]) else "", entry[1], entry[2]],
						ChatType.SYSTEM,
					)
			return true
		"/trade":
			var partner: RemoteCharacter = find_remote_by_name(rest)
			if partner != null:
				trade_client.request(partner.character_id)
				return true
			hud.chat_log.add_line(
				"%s isn't on this map." % rest if not rest.is_empty() else "Usage: /trade <name>",
				ChatType.SYSTEM,
			)
			return true
	return false


## A user's map chat (USER_CHAT): the log line, and the balloon over the speaker for 5 s. Only the local character
## is shown so far, so other users' lines are only logged.
func _show_user_chat(message: Dictionary) -> void:
	# A blacklisted user's chat is dropped (social.md Buddy 8).
	if buddy_client != null and buddy_client.is_blacklisted(str(message["name"])):
		return
	var flags: int = int(message["flags"])
	var line: String = CHAT_LINE % [message["name"], message["text"]]
	if flags & Packet.CHAT_LOG:
		hud.chat_log.add_chat_line(
			line,
			ChatType.ADMIN if message["admin"] else ChatType.NORMAL,
			str(message["name"]),
			str(message["text"]),
		)
	if flags & Packet.CHAT_BALLOON:
		_show_balloon(int(message["character_id"]), line)


## A party skill's mask (skills.md 19): 0x80 without a party; else bit 5 − slot for the character itself and for
## each member in the map, not dead, inside the skill level's box from the character (half-open, mirrored when
## facing right).
func _get_party_mask(skill: SkillData, skill_level: int) -> int:
	var members: Array = party_client.get_members()
	if members.is_empty() or player == null:
		return Packet.NO_PARTY_MASK
	var level: Dictionary = (
		skill.levels[clampi(skill_level, 1, skill.levels.size()) - 1] if not skill.levels.is_empty() else { }
	)
	var box := Rect2i()
	if level.get("lt") is Vector2i and level.get("rb") is Vector2i:
		box = Rect2i(level["lt"], (level["rb"] as Vector2i) - (level["lt"] as Vector2i))
		if not MoveAction.is_facing_left(player.controller.move_action):
			box = Rect2i(-box.end.x, box.position.y, box.size.x, box.size.y)
	var at := Vector2i(int(player.controller.x), int(player.controller.y))
	var mask: int = 0
	for slot: int in members.size():
		var member_id: int = int(members[slot]["character_id"])
		var bit: int = 1 << (Packet.PARTY_SLOT_BITS - 1 - slot)
		if is_own(member_id):
			mask |= bit
			continue
		var remote_character: RemoteCharacter = remote_characters.get(member_id)
		if remote_character == null or MoveAction.get_action(remote_character.playback.move_action) == MoveAction.DEAD:
			continue
		if Rect2i(box.position + at, box.size).has_point(
			Vector2i(int(remote_character.playback.x), int(remote_character.playback.y))
		):
			mask |= bit
	return mask


## Puts the party HP bar over every other player in the map who is in the character's party (none over the character
## itself), filled from the last HP the server sent (empty before any).
func _refresh_party_bars() -> void:
	var member_ids: Array = party_client.get_members().map(
		func(member: Dictionary) -> int:
			return int(member["character_id"]),
	)
	for remote_character: RemoteCharacter in remote_characters.values():
		remote_character.set_party_member(remote_character.character_id in member_ids)
		if remote_character.party_bar != null and _party_hp.has(remote_character.character_id):
			var hp: Array = _party_hp[remote_character.character_id]
			remote_character.party_bar.set_hp(int(hp[0]), int(hp[1]))
	_refresh_party_hp_window()


## The Party HP window's rows (ui-windows.md 55): each member in slot order, in the map when it is the character or
## another player here, its gauge from the character's own stats or the member's last HP.
func _refresh_party_hp_window() -> void:
	var rows: Array[Dictionary] = []
	var own_id: int = get_own_character_id()
	for member: Dictionary in party_client.get_members():
		var member_id: int = int(member["character_id"])
		var own: bool = member_id == own_id
		var in_map: bool = own or remote_characters.has(member_id)
		var fill: int = 0
		if own:
			fill = PartyHpWindow.get_fill(player_stats.hp, player_stats.total_max_hp, true)
		elif in_map and _party_hp.has(member_id):
			fill = PartyHpWindow.get_fill(int(_party_hp[member_id][0]), int(_party_hp[member_id][1]), false)
		rows.append(
			{
				"character_id": member_id,
				"name": str(member["name"]),
				"leader": member_id == int(party_client.party["leader_id"]),
				"online": int(member["channel"]) != Parties.OFFLINE,
				"in_map": in_map,
				"fill": fill,
			}
		)
	hud.show_party_hp(rows)


## Shows [param line] in a balloon over the character [param character_id] (the local one or another player in the
## map), replacing its last one.
func _show_balloon(character_id: int, line: String) -> void:
	var own: bool = is_own(character_id)
	# Another player's line shows over it.
	var speaker: RemoteCharacter = remote_characters.get(character_id)
	if not own and speaker != null:
		if speaker.has_meta(&"balloon") and is_instance_valid(speaker.get_meta(&"balloon")):
			(speaker.get_meta(&"balloon") as Node).queue_free()
		# Their Chat Ring's style, or the dead balloon (audit P56-09), as for the character's own.
		var remote_style: String = (
			DEAD_BALLOON_STYLE
			if speaker.is_dead()
			else str(int(speaker.rings.get("chatBalloon", 0)))
		)
		if Assets.has_chat_balloon(remote_style):
			speaker.set_meta(
				&"balloon",
				ChatBalloon.show_over(
					chat_balloon_layer,
					Assets.chat_balloon(remote_style),
					line,
					speaker,
					Vector2i(0, -speaker.avatar.get_height()),
				),
			)
		return
	if own and player != null:
		if is_instance_valid(player_balloon):
			player_balloon.queue_free()
		# A worn Chat Ring's style; a style without art shows no balloon at all (social.md "Balloon styles").
		var style: String = DEAD_BALLOON_STYLE if player.controller.dead else str(player.get_ring_value("chatBalloon"))
		if not Assets.has_chat_balloon(style):
			return
		player_balloon = ChatBalloon.show_over(
			chat_balloon_layer,
			Assets.chat_balloon(style),
			line,
			player,
			Vector2i(0, -player.avatar.get_height()),
		)


## A chat line for a target other than All: party lines go to the party (logged at once, with a balloon over the
## character); buddy and group chat aren't built yet.
func _on_group_chat_submitted(to_target: int, text: String) -> void:
	if to_target == ChatInput.WHISPER_TARGET:
		whisper_client.send_line(text)
		return
	if to_target == BUDDY_TARGET:
		buddy_client.send_chat(text)
		return
	if to_target == PARTY_TARGET and party_client.send_chat(text) and connection != null:
		_show_balloon(connection.character_id, PartyClient.CHAT_LINE % [player_stats.character_name, text])


## Result 14's notice (quests.md result 14; Phase 3 audit QST-07): "%s item inventory is full." with the tabs of the
## act's items for the character joined with " or " (SP 2231 / 2232), wrapped in SP 3076 when the act takes mesos.
func _get_quest_full_text(quest_id: int) -> String:
	var quest: QuestData = Assets.quest(quest_id)
	if quest == null:
		return ""
	var started: bool = quests.records.get_state(quest_id) == QuestRecords.State.STARTED
	var act: Dictionary = quest.complete_act if started else quest.start_act
	var tabs: PackedStringArray = []
	for entry: Dictionary in QuestData.get_entries(act, "item"):
		if int(entry.get("count", 1)) <= 0 or not QuestData.fits_entry(entry, player_stats.job, player_stats.gender):
			continue
		var tab: String = TAB_NAMES.get(ItemData.get_tab(int(entry.get("id", 0))), "")
		if not tab in tabs:
			tabs.append(tab)
	var text: String = QUEST_INVENTORY_FULL % QUEST_OR.join(tabs)
	return QUEST_MONEY_OR % text if int(act.get("money", 0)) < 0 else text


## Shows a system message (MESSAGE) as a side message: EXP gained, or a pickup's result.
func _show_system_message(message: Dictionary) -> void:
	if player == null:
		return
	var text: String = ""
	var color := Color.WHITE
	match int(message["type"]):
		Packet.MESSAGE_INC_EXP:
			# In chat (quest rewards): the base line goes to the chat log, gray (exp.md 4; Phase 3 audit QST-01).
			if bool(message.get("in_chat", false)):
				hud.chat_log.add_line(EXP_MESSAGE % int(message["exp"]), ChatType.GRAY)
				return
			text = EXP_MESSAGE % int(message["exp"])
			# Yellow unless the white flag is set (exp.md 4).
			if not bool(message.get("white", false)):
				color = SideMessages.EXP_COLOR
			# The party bonus follows in the EXP yellow (SP 2624), only when there is one.
			if int(message.get("party", 0)) > 0:
				hud.side_messages.add_line(text, color)
				text = PARTY_EXP_MESSAGE % int(message["party"])
				color = SideMessages.EXP_COLOR
		Packet.MESSAGE_INC_MESO:
			var mesos: int = int(message["amount"])
			hud.chat_log.add_line((MESO_GAINED % mesos) if mesos > 0 else (MESO_LOST % mesos), ChatType.GRAY)
		Packet.MESSAGE_INC_FAME:
			var fame: int = int(message["amount"])
			hud.chat_log.add_line((FAME_GAINED % fame) if fame > 0 else (FAME_LOST % fame), ChatType.GRAY)
		Packet.MESSAGE_DROP_PICKUP:
			match int(message["result"]):
				Packet.PICKUP_MESOS:
					text = MESO_MESSAGE % int(message["count"])
				Packet.PICKUP_ITEM:
					var item: ItemData = Assets.item(int(message["item_id"]))
					text = ITEM_MESSAGE % [
						item.item_name if item != null else str(message["item_id"]),
						int(message["count"]),
					]
				Packet.PICKUP_INVENTORY_FULL:
					text = INVENTORY_FULL_MESSAGE
				Packet.PICKUP_UNAVAILABLE:
					text = UNAVAILABLE_MESSAGE
				Packet.PICKUP_MESO_CAP:
					text = MESO_CAP_MESSAGE
		Packet.MESSAGE_INC_SP:
			# The chat log, gray; the level is the job's grade (exp.md 16).
			hud.chat_log.add_line(SP_MESSAGE % [_get_job_grade(int(message["job"])), int(message["sp"])], ChatType.GRAY)
	if not text.is_empty():
		hud.side_messages.add_line(text, color)


## User effect 8's effect form (quests.md 1c): [param text] in the side messages, Effect/Quest.img/[param effect] as a
## free effect on the character (z 398500: above balloons, under damage numbers; no sound). It follows the character:
## the client hands Effect_General the user's own position vector (Phase 3 check VER-08, L-M).
func _show_quest_effect(text: String, effect: int) -> void:
	if not text.is_empty():
		hud.side_messages.add_line(text)
	var art: SpriteAnimationSetData = Assets.effect(QUEST_EFFECT) if effect >= 0 else null
	if art == null or player == null:
		return
	var shown: OneShotEffect = OneShotEffect.play(
		free_effect_layer,
		art.get_animation(str(effect)),
		Vector2(player.shown_position),
	)
	if shown == null:
		return
	var follow := RemoteTransform2D.new()
	follow.update_rotation = false
	follow.update_scale = false
	player.add_child(follow)
	follow.remote_path = follow.get_path_to(shown)
	shown.tree_exiting.connect(follow.queue_free)


## The items a quest gave and took, one gray chat line each: "%s x%d earned. (%s)" / "%s x%d has been lost. (%s)"
## with the item's tab (SP 234 / 237; the tab names Equip / Use / Setup / Etc / Dec. / Cash, quests.md 1a).
func _show_quest_items(entries: Array) -> void:
	for entry: Array in entries:
		var item_id: int = int(entry[0])
		var count: int = int(entry[1])
		var item: ItemData = Assets.item(item_id)
		var item_name: String = item.item_name if item != null else str(item_id)
		var tab: String = TAB_NAMES.get(ItemData.get_tab(item_id), "")
		var line: String = (
			(ITEM_EARNED % [item_name, count, tab])
			if count > 0
			else (ITEM_LOST % [item_name, -count, tab])
		)
		hud.chat_log.add_line(line, ChatType.GRAY)


## A job's grade for the SP message: 0 for a Beginner, 1 for a 1st job, then the 2nd job onward.
static func _get_job_grade(job: int) -> int:
	if job % 1000 == 0:
		return 0
	return 1 if job % 100 == 0 else job % 10 + 2


## Starts the NPCs placed in the map, in placement order, in the layer of their foothold (hidden ones are left
## out). The placed mobs are the server's spawn points: it spawns them.
func _spawn_life() -> void:
	for placed: Node2D in map.get_placed_life():
		var spawn: LifeData = placed.call(&"to_life_data")
		if spawn.hidden or placed is Mob:
			placed.queue_free()
			continue
		var foothold: Foothold = space.get_foothold(spawn.foothold_id)
		var container: Node2D = get_life_container(foothold.layer if foothold != null else 0)
		if placed.get_parent() != container:
			placed.reparent(container, false)
		var npc: Npc = placed
		npc.spawn(space)
		_follow_layer(npc, npc.playback)
		npc.spoke.connect(_on_npc_spoke.bind(npc))
		npc.get_citizen_line = _get_citizen_line
		npcs.append(npc)
	for index: int in MapScene.LAYER_COUNT:
		LifeDrawOrder.sort(get_life_container(index))


## Starts NPC [param npc_id] standing at [param at] (a house's storage / crafting furniture; housing.md 13), on
## the foothold below it, and returns it; null without its data.
func add_npc(npc_id: int, at: Vector2i) -> Npc:
	var path: String = NpcSceneBuilder.get_scene_path(Assets.root, npc_id)
	var npc: Npc = load(path).instantiate() as Npc if ResourceLoader.exists(path) else null
	if npc == null:
		var npc_data: NpcData = Assets.npc(npc_id)
		if npc_data == null:
			return null
		npc = NpcSceneBuilder.build(npc_data)
	var foothold: Foothold = space.find_foothold_below(at.x, at.y - 1)[0]
	npc.position = Vector2(at)
	npc.foothold_id = foothold.id if foothold != null else 0
	npc.range_left = at.x
	npc.range_right = at.x
	var container: Node2D = get_life_container(foothold.layer if foothold != null else 0)
	container.add_child(npc)
	npc.spawn(space)
	_follow_layer(npc, npc.playback)
	npc.spoke.connect(_on_npc_spoke.bind(npc))
	npcs.append(npc)
	LifeDrawOrder.sort(container)
	return npc


## Removes [param npc] added by [method add_npc].
func remove_npc(npc: Npc) -> void:
	npcs.erase(npc)
	if is_instance_valid(npc):
		npc.queue_free()


func _spawn_player() -> void:
	var portal: PortalData = data.find_portal(spawn_portal)
	var spawn_position := Vector2i(portal.x, portal.y - SPAWN_RAISE) if portal != null else Vector2i.ZERO
	if _transfer_chase != null:
		spawn_position = _transfer_chase
		_transfer_chase = null
	player = Player.new()
	player.name = &"Player"
	player.inventory = inventory
	if player_stats == null:
		player_stats = CharacterStats.new()
	player.stats = player_stats
	hud.character_stats = player_stats
	var options := GameOptions.get_options()
	if options.character_name != player_stats.character_name:
		options.load_social(player_stats.character_name)
		hud.apply_character_options()
	hud.key_router.skill_handler = func(skill: int) -> void:
		if player != null:
			player.request_skill(skill)
	player.skill_cooldowns = skill_cooldowns
	player.show_message = func(text: String) -> void:
		hud.chat_log.add_line(text, ChatType.SYSTEM)
	player.show_notice = hud.show_notice
	# Each map's new character: its party skills and Heal reach the party members.
	player.get_party_mask = _get_party_mask
	hud.buff_tray.temporary = player_stats.temporary
	hud.buff_tray.stats = player_stats
	hud.buff_tray.get_now = func() -> int:
		return time_ms
	if not _player_look.is_empty():
		player.look = _player_look
	elif player_weapon != 0:
		player.look = player.look + [["Weapon", player_weapon]]
	get_life_container(0).add_child(player)
	player.spawn(space, spawn_position.x, spawn_position.y)
	# The tag (relative z 2) goes in first, so z-3 art restored below draws over it (map-rendering.md 14).
	_player_tag = NameTag.for_character(player_stats.character_name)
	_player_tag.style = player.get_ring_value("nameTag")
	player.add_child(_player_tag)
	# Diseases carry over a map change: their art comes back on the new character (Phase 3 audit LIF-05).
	for stat: int in TemporaryStats.DISEASES.values() + [TemporaryStats.SLOW]:
		if player_stats.temporary.regular.has(stat):
			player.set_disease_art(player_stats.temporary.get_reason(stat), true)
	player.portals = portals
	player.map_info = data.info
	player.damage_shown.connect(_show_damage)
	# Controller mode re-picks the NPCs' quest icons (their pad variants; M: CW picks them at the next refresh).
	if not hud.controller.mode_changed.is_connected(_on_controller_mode):
		hud.controller.mode_changed.connect(_on_controller_mode)
	# The pouches react to a hit before the HP falls, and watch after a skill's cost (pets.md "HP / MP pouch" 6).
	player.damage_taken.connect(
		func(hp_damage: int, mp_damage: int, line: int, line_count: int) -> void:
			if pet_client != null:
				pet_client.on_hit(time_ms, hp_damage, mp_damage, line, line_count),
	)
	player.cost_paid.connect(
		func(hp_cost: int, mp_cost: int) -> void:
			if pet_client != null:
				pet_client.on_cost_paid(hp_cost, mp_cost),
	)
	player.top_layer = hud.world_overlay
	player.is_dialog_open = func() -> bool:
		return hud.is_npc_dialog_open() or hud.is_trade_window_open() or hud.is_modal_open()
	player.frozen_field = data.info != null and int(data.info.properties.get("fieldType", 0)) == TRUTH_BOOTH_FIELD_TYPE
	player.portal_entered.connect(_on_portal_entered)
	player.swung.connect(_on_swung)
	player.seats = data.seats
	player.sit_requested.connect(
		func(seat: int, chair: int) -> void:
			send(Packet.sit(seat, chair)),
	)
	# House furniture seats (housing.md 14).
	player.furniture_sit = func() -> bool:
		return housing_client != null and housing_client.try_sit()
	player.furniture_stood.connect(
		func() -> void:
			if housing_client != null:
				housing_client.on_stood(),
	)
	# The character records its movement; each flush sends the path for the others to play back.
	player.controller.path = MovePath.new()
	player.controller.path.short_flush = true
	player.controller.path.begin(int(player.controller.x), int(player.controller.y), 0, 0)
	player.controller.move_path_sent.connect(_on_move_path_sent)
	player.controller.force_flush_check = _is_reserved_transfer_ready
	# There is no chat window yet to show system messages in.
	_follow_layer(player, player.controller)
	player.reparent(get_life_container(player.controller.layer), false)


## Has the server spawn [member extra_mobs] on the ground near the player, alternating sides, 120 px apart.
func _spawn_extra_mobs() -> void:
	if connection == null:
		return
	for index: int in extra_mobs.size():
		@warning_ignore("integer_division")
		var offset: int = (index / 2 + 1) * 120 * (1 if index % 2 == 0 else -1)
		var x: int = int(player.controller.x) + offset
		var below: Array = space.find_foothold_below(x, int(player.controller.y) - 60)
		if below[0] != null:
			connection.send(Packet.debug_spawn_mob(extra_mobs[index], x, int(below[1]), (below[0] as Foothold).id))


## Hides the map and stops it (the Cash Shop shows instead), or shows it again.
func set_world_hidden(world_hidden: bool) -> void:
	if _content != null:
		_content.visible = not world_hidden
		_content.process_mode = Node.PROCESS_MODE_DISABLED if world_hidden else Node.PROCESS_MODE_INHERIT


## Keeps [param node] in the life container of [param controller]'s layer.
func follow_layer(node: Node2D, controller: MovementController) -> void:
	_follow_layer(node, controller)


## Whether the local character (or its pet) may try for [param drop] ([method _may_pick_up]).
func may_pick_up(drop: DropView) -> bool:
	return _may_pick_up(drop)


## Moves [param node] to the life container of its controller's layer whenever that layer changes. The handler
## must not capture [param controller]: its own signal holding it would keep it (and the map's space) alive.
func _follow_layer(node: Node2D, controller: MovementController) -> void:
	controller.layer_changed.connect(
		func(layer: int) -> void:
			_move_to_layer.call_deferred(node, get_life_container(layer)),
	)


func _move_to_layer(node: Node2D, container: Node2D) -> void:
	node.reparent(container, false)
	LifeDrawOrder.sort(container)
