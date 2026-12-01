## Shared helpers for the physics tests: real Classic World maps, controllers
## placed on them and per-tick state traces.
extends RefCounted

## The client's logic tick.
const TICK_MS: int = 30
## Henesys: flat town ground, two ladders, walled platforms (group 4).
const HENESYS: int = 10001000
## Henesys Hunting Ground I: ladders, ropes, walker and jumper spawns.
const HUNTING_GROUND: int = 10001010
## A map with a few steep (slipping) floors.
const STEEP_MAP: int = 10000000
## A map whose footholds forbid falling down.
const FORBID_FALL_MAP: int = 10001082
## The names of every CRand32 a mob controller owns (debug/sync_replay.gd).
const MOB_GENERATORS: PackedStringArray = [
	"random",
	"wander_random",
	"area_random",
	"chase_x_random",
	"chase_y_random",
	"foothold_random",
	"offset_random",
	"height_random",
]


## The physical space of [param map_id] with the converted constants.
static func space_of(map_id: int) -> PhysicalSpace:
	return PhysicalSpace.new(Assets.map(map_id), Assets.physics_constants())


## A player controller with a default character's CW shoe (speed and jump
## 100), standing on [param on] at [param x] (or airborne at [param y] when
## [param on] is null).
static func player_at(
	space: PhysicalSpace,
	x: int,
	on: Foothold = null,
	y: int = 0,
) -> PlayerMovementController:
	var controller := PlayerMovementController.new(space)
	controller.attributes = MovementAttributes.for_character(100, 100)
	var at_y: int = on.height_at(x) if on != null else y
	controller.place(x, at_y, 0.0, 0.0, 0, on)
	return controller


## Seeds every generator of [param mob] from [param base] (fixed per index).
static func seed_mob(mob: MobMovementController, base: int = 0x1000) -> void:
	for index: int in MOB_GENERATORS.size():
		var generator := CRand32.new(base + index, base + 0x1000 + index, base + 0x2000 + index)
		mob.set(MOB_GENERATORS[index], generator)


## A mob of template [param mob_id] standing on [param on] at [param x],
## seeded, with its home there unless [param homeless].
static func mob_at(
	space: PhysicalSpace,
	mob_id: int,
	x: int,
	on: Foothold,
	homeless: bool = false,
) -> MobMovementController:
	var data: MobData = Assets.mob(mob_id)
	var mob := MobMovementController.new(space)
	seed_mob(mob)
	mob.setup(data.get_move_ability(), on.group, data.create_movement_attributes())
	var y: int = on.height_at(x)
	mob.place(x, y, 0.0, 0.0, 1, on)
	if not homeless:
		mob.set_home(Vector2i(x, y), on)
	return mob


## The state of [param controller] as plain values: x, y, vx, vy, the path
## foothold (minus a ladder id) and the packed move action.
static func state_of(controller: MovementController) -> Array:
	return [
		controller.x,
		controller.y,
		controller.vx,
		controller.vy,
		controller.get_path_foothold(),
		controller.move_action,
	]


## Runs [param ticks] player ticks holding ([param horizontal],
## [param vertical]); returns each tick's [method state_of].
static func run_player(
	controller: PlayerMovementController,
	ticks: int,
	horizontal: int = 0,
	vertical: int = 0,
) -> Array:
	var trace: Array = []
	for tick: int in ticks:
		controller.set_input(horizontal, vertical)
		controller.work(TICK_MS)
		trace.append(state_of(controller))
	return trace


## Runs [param ticks] plain ticks of [param controller]; returns each tick's
## [method state_of].
static func run(controller: MovementController, ticks: int) -> Array:
	var trace: Array = []
	for tick: int in ticks:
		controller.work(TICK_MS)
		trace.append(state_of(controller))
	return trace


## The smallest y (highest point) in [param trace].
static func apex_of(trace: Array) -> float:
	var apex: float = INF
	for state: Array in trace:
		apex = minf(apex, state[1])
	return apex


## The largest |vx| in [param trace].
static func top_speed_of(trace: Array) -> float:
	var top: float = 0.0
	for state: Array in trace:
		top = maxf(top, absf(state[2]))
	return top
