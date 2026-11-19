## Friendly mobs on the client (decomp/spec/mobs.md "Friendly mobs" 16c-16j; the Moon Bunny party quest): every
## update each other mob takes the friendly mob nearest to it; the ones this client controls chase it while they
## have no chase target, and the client controlling the friendly mob reports a mob whose body overlaps it, at most
## once per [constant CONTACT_INTERVAL_MS] per friendly mob. The server decides the damage.
class_name FriendlyMobs
extends RefCounted

## A friendly mob's touches are reported this far apart (mobs.md 16f).
const CONTACT_INTERVAL_MS: int = 1500


## One update over [param mobs] at field time [param now_ms] (mobs.md 16e-16f; CMob::Update's friendly-mob pass).
static func update(mobs: Array[Mob], now_ms: int, player: Player) -> void:
	var friendly: Array[Mob] = []
	for mob: Mob in mobs:
		if mob.is_friendly() and mob.can_be_chased():
			friendly.append(mob)
	if friendly.is_empty():
		return
	for mob: Mob in mobs:
		if mob.is_friendly():
			continue
		var victim: Mob = find_nearest(mob, friendly)
		if victim == null:
			continue
		mob.chase_friendly(victim)
		# The contact test runs on the friendly mob's controller only; the attacker's state isn't checked (the
		# server validates).
		if victim.controlled and victim.can_report_mob_hit(now_ms) and overlaps(victim, mob):
			victim.report_mob_hit(mob, now_ms, player)


## The mob of [param friendly] nearest to [param mob] (squared distance of the two positions, no range limit;
## the first on a tie), or null.
static func find_nearest(mob: Mob, friendly: Array[Mob]) -> Mob:
	var nearest: Mob = null
	var best: int = 0
	for candidate: Mob in friendly:
		var distance: int = (candidate.shown_position - mob.shown_position).length_squared()
		if nearest == null or distance < best:
			nearest = candidate
			best = distance
	return nearest


## Whether the two mobs' current-frame body rects strictly overlap (max(left) < min(right) and max(top) <
## min(bottom); mobs.md 16f). Assumed (M): the unshrunk frame bounds ([method Mob.get_body_area]).
static func overlaps(victim: Mob, attacker: Mob) -> bool:
	return rects_overlap(victim.get_body_area(), attacker.get_body_area())


static func rects_overlap(first: Rect2i, second: Rect2i) -> bool:
	if not first.has_area() or not second.has_area():
		return false
	return (
		maxi(first.position.x, second.position.x) < mini(first.end.x, second.end.x)
		and maxi(first.position.y, second.position.y) < mini(first.end.y, second.end.y)
	)
