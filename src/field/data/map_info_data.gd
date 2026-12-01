@tool
## General map settings converted from a map's "info" node.
class_name MapInfoData
extends Resource

## Bits of [member view_range_edges].
enum ViewRangeEdge {
	LEFT = 1,
	TOP = 2,
	RIGHT = 4,
	BOTTOM = 8,
}

## Bits of [member field_limit] the clone uses (CField::DumpFieldAttributes 0x142187B40 names them).
enum FieldLimit {
	## "Limit Jump": the jump key doesn't jump (Classic World 0x141891A60).
	LIMIT_JUMP = 1 << 0,
	## "Limit Skill": only blocks movement skills (Teleports, Rushes; decomp/spec/skills.md 5.2).
	LIMIT_MOVE_SKILLS = 1 << 1,
	## No summoning sacks ("You can't use that on this map."; items.md "Special consumables" 2).
	NO_SUMMON_SACK = 1 << 2,
	## No Mystic Door (and no Return Scroll to My Home; housing.md 3).
	NO_MYSTIC_DOOR = 1 << 3,
	## No channel change or Cash Shop on the map (field.md "Field limits").
	NO_MIGRATE = 1 << 4,
	## No return scrolls at all (items.md "Return scrolls" 1).
	NO_RETURN_SCROLL = 1 << 5,
	## No return scrolls to a named town (moveTo other than the nearest town; items.md "Return scrolls" 2).
	NO_TOWN_SCROLL = 1 << 8,
	## No HP / MP potions (stat-change items): a manual use shows "This item cannot be used here.", the pet's pouch is
	## refused silently (pets.md "HP / MP pouch" 6; live only 089000000).
	NO_POTIONS = 1 << 10,
	## No weather (cash) items: "You can't use that on this map." (field.md "Weather" 1).
	NO_WEATHER = 1 << 14,
	## Only movement skills (and the map's "allowedMoveSkill") may be used (skills.md 5.2).
	ONLY_MOVE_SKILLS = 1 << 28,
	## "Limit FallDown": no down-jumps (Classic World 0x141891C60).
	LIMIT_FALL_DOWN = 1 << 17,
	## No EXP lost on death, and no Safety Charm used (decomp/spec/field.md 140).
	NO_EXP_LOSS = 1 << 19,
	## "No Damage On Falling" (Classic World 0x141891CC0).
	NO_FALL_DAMAGE = 1 << 20,
	## Nothing may be dropped: items or mesos ("You cannot drop the item here.").
	NO_DROP = 1 << 22,
	## No quest alert: the head bulb isn't shown (quests.md 14a; live only 089000000).
	NO_QUEST_ALERT = 1 << 25,
	## The minimap opens in its full state on entry (decomp/spec/field.md "Field limits" 27).
	EXPAND_MINIMAP = 1 << 27,
	## Every window closes on entry (field.md "Field limits" 30).
	CLOSE_WINDOWS = 1 << 30,
}

## Background music path inside Sound (WZ "bgm"), e.g. "Bgm01/CavaBien".
@export var bgm: String
## Map to return to on death or scroll (WZ "returnMap").
@export var return_map: int
## Map to be sent to on login/reconnect (WZ "forcedReturn").
@export var forced_return: int
@export var town: bool
## True when the whole map is underwater (WZ "swim").
@export var swim: bool
## True when the whole map allows flying (WZ "fly").
@export var fly: bool
## Field movement-speed multiplier, 0 when unset (WZ "fs").
@export var field_speed: float
@export var mob_rate: float = 1.0
## Which view-range edges the map defines (WZ "VRLeft", "VRTop", "VRRight", "VRBottom"); the others
## fall back to the movement bounds.
@export_flags("Left", "Top", "Right", "Bottom") var view_range_edges: int
@export var view_range_left: int
@export var view_range_top: int
@export var view_range_right: int
@export var view_range_bottom: int
## True when the view range also limits movement (WZ "VRLimit").
@export var view_range_limits_movement: bool
## Bit flags restricting skills/actions in the map (WZ "fieldLimit").
@export var field_limit: int
## Every other info property, keyed by its WZ name.
@export var properties: Dictionary = { }
