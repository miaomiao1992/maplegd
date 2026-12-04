## A worn item's own effect animation (`Effect/ItemEff.img/<id>`; avatar.md 33a): which state of the effect the
## character's action shows, and whether the character's Effects Settings let it draw.
##
## Live Classic World has three such items: the cape 1107010, the cape 1107063 (the Tania Cloak's fire wings) and
## the earring 1032024. The converted set ([method Assets.item_effects]) keys them "<item id>/<state>".
class_name ItemEffects
extends RefCounted

## The state every action falls back to, and the one back views fall back to first (the earring only has these two).
const DEFAULT_STATE: StringName = &"default"
const BACK_STATE: StringName = &"backDefault"
## An effect with this key set keeps drawing whatever its slot's toggle says (avatar.md 33a). No live item has it,
## so it is only a guard; assumed to arrive among the effect node's properties, as its siblings "z" and "pos" do.
const IGNORE_OPTION: String = "ignoreEffectOption"
## Where the effect hangs: 1 on the head's brow point, else the character's own position (ui-windows.md
## "501xxxx effects": the equip effect layers are placed like the head layer).
const HEAD_POS: int = 1

## Which Effects Settings flag a slot's effect obeys, by [EquipSlots] slot (avatar.md 33a). The other slots'
## effects, the earring 1032024's among them, have no flag.
const TOGGLE_BY_SLOT: Dictionary[int, int] = {
	EquipSlots.CAP: EffectOptions.Flag.CAP,
	EquipSlots.CAPE: EffectOptions.Flag.CAPE,
	EquipSlots.WEAPON: EffectOptions.Flag.WP_NORMAL,
}


## The effect animation item [param item_id] shows while the character plays [param action], or null when it has
## none or [param options] ([EffectOptions] bits) hides it.
static func get_animation(
	effects: SpriteAnimationSetData,
	item_id: int,
	action: StringName,
	options: int,
) -> SpriteAnimationData:
	if effects == null:
		return null
	var state: StringName = get_state(effects, item_id, action)
	if state.is_empty():
		return null
	var shown: SpriteAnimationData = effects.get_animation(get_key(item_id, state))
	if shown == null or shown.frames.is_empty() or not is_shown(item_id, options, shown):
		return null
	return shown


## The state of item [param item_id]'s effect that [param action] shows: the action's own name when the effect has
## it, else [constant BACK_STATE] for the poses seen from behind (assumed: live CW's only effect with that state,
## the earring 1032024, has no per-action state), else [constant DEFAULT_STATE]. Empty when the item has no effect.
static func get_state(effects: SpriteAnimationSetData, item_id: int, action: StringName) -> StringName:
	if effects.animations.has(get_key(item_id, action)):
		return action
	if action in Avatar.BACK_VIEW_ACTIONS and effects.animations.has(get_key(item_id, BACK_STATE)):
		return BACK_STATE
	return DEFAULT_STATE if effects.animations.has(get_key(item_id, DEFAULT_STATE)) else &""


## The key of item [param item_id]'s [param state] in the converted set.
static func get_key(item_id: int, state: StringName) -> String:
	return "%d/%s" % [item_id, state]


## Whether [param options] ([EffectOptions] bits) let item [param item_id]'s effect [param animation] draw: its
## slot's flag must be on, unless the effect ignores the settings ([constant IGNORE_OPTION]) or its slot has no
## flag (avatar.md 33a).
static func is_shown(item_id: int, options: int, animation: SpriteAnimationData) -> bool:
	if animation != null and int(animation.get_property(IGNORE_OPTION, 0)) != 0:
		return true
	var slot: int = EquipSlots.get_slot(item_id)
	if not TOGGLE_BY_SLOT.has(slot):
		return true
	return EffectOptions.is_on(options, TOGGLE_BY_SLOT[slot])
