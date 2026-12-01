## A mob's Enemy Info ([Mob]): the over-head HP gauge, made once when the mob spawns, and the name tag with its level
## badge, made once on the first HP indicator; both are the mob's children, shown while the indicators keep them
## alive and Enemy Info has their bit (ui-windows.md 73b).
class_name MobInfoView
extends RefCounted

## Enemy Info's bits (ui-windows.md 73b).
const NAME_INFO_BIT: int = 1
const HP_INFO_BIT: int = 2

var _mob: Mob
## The over-head HP gauge, made when the mob spawns (placed mobs freed unspawned never make one).
var _hp_gauge: MobHpGauge
## The name tag with its level badge, built on the first HP indicator.
var _name_tag: MobNameTag
## The mob is dying: the gauge and the tag are gone for good.
var _dismissed: bool = false


func _init(mob: Mob) -> void:
	_mob = mob


## Takes the gauge and the tag away for good: the mob's death animation starts (live; not when its killing hit is only
## queued).
func dismiss() -> void:
	_dismissed = true
	if _hp_gauge != null:
		_hp_gauge.visible = false
	if _name_tag != null:
		_name_tag.visible = false


## Makes the HP gauge (once, as the mob spawns).
func build_gauge() -> void:
	_hp_gauge = MobHpGauge.new()
	_mob.add_child(_hp_gauge)


## Shows an HP indicator of [param percent] received at [param now_ms] (MOB_HP_INDICATOR), queued behind the
## others; bosses ignore it (mobs.md 13). The first one builds the name tag (ui-drawing.md "Mobs"), unless the mob
## is hideName.
func show_hp_indicator(percent: int, now_ms: int) -> void:
	var data: MobData = _mob.data
	if _hp_gauge == null or data == null or data.is_boss():
		return
	_hp_gauge.add_indicator(percent, now_ms)
	if _name_tag == null and int(data.get_info("hideName", 0)) == 0:
		# The scene's template doesn't keep the name; the mob's data does.
		var named: MobData = Assets.mob(_mob.template_id)
		_name_tag = MobNameTag.create(
			named.mob_name if named != null else data.mob_name,
			MobNameTag.get_badge_level(data, _mob.template_id),
		)
		_name_tag.visible = false
		_mob.add_child(_name_tag)


## A friendly mob's HP from its damage message (mobs.md 16h): the gauge at hp × 100 / max HP percent (integer
## division), red, without a trail. No name tag is built (only HP indicators build it).
func show_friendly_hp(hp: int, max_hp: int, now_ms: int) -> void:
	if _hp_gauge == null or max_hp <= 0:
		return
	@warning_ignore("integer_division")
	_hp_gauge.show_friendly(maxi(hp, 0) * 100 / max_hp, now_ms)


## Applies the indicators due by [param now_ms] and shows or hides the gauge and the tag (every tick, once the
## gauge exists).
func update(now_ms: int) -> void:
	if _hp_gauge == null:
		return
	_hp_gauge.update(now_ms)
	_show_mob_info()


## The gauge over the body (its top center − (26, 30)) and the tag under the feet, while the indicators keep them
## alive, each only while Enemy Info has its bit (ui-windows.md 73b: 1 Name, 2 HP, 3 both; read every frame).
func _show_mob_info() -> void:
	var alive: bool = _hp_gauge.is_alive() and not _dismissed
	var mob_info: int = GameOptions.get_options().get_value(GameOptions.MOB_INFO)
	_hp_gauge.visible = alive and mob_info & HP_INFO_BIT != 0 and int(_mob.data.get_info("hideHP", 0)) == 0
	if _hp_gauge.visible:
		var body: Rect2i = _mob.get_body_area()
		var top_center := (
			Vector2(body.get_center().x, body.position.y) if body.has_area() else Vector2(_mob.shown_position)
		)
		_hp_gauge.position = (top_center + MobHpGauge.OFFSET - _mob.position).floor()
	if _name_tag != null:
		_name_tag.visible = alive and mob_info & NAME_INFO_BIT != 0
