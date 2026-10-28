## PetView (life/pet_view.gd): the action its movement picks, and the hungry look (pets.md "Hunger" 2a: a hungry pet
## standing still plays "hungry" instead of stand0; moving it walks as usual) and the ride on a climbing owner's back.
extends "res://test/fixtures/cw_test.gd"

const Helpers: GDScript = preload("res://test/unit/physics/physics_helpers.gd")
const BLACK_KITTY: int = 5000004


func _make(movement: MovementController) -> PetView:
	var view: PetView = PetView.create(BLACK_KITTY, "Teto", 0, movement)
	add_child_autofree(view)
	return view


func _shown(view: PetView) -> SpriteAnimationData:
	return (view.get_node(^"Body").get_child(0) as SpriteAnimationPlayer).animation


func test_a_hungry_pet_standing_plays_hungry() -> void:
	var movement := MovementController.new(Helpers.space_of(Helpers.HENESYS))
	movement.move_action = MoveAction.make(MoveAction.STAND, true)
	var view: PetView = _make(movement)
	view.tick(30)
	assert_eq(_shown(view), view.data.animations[PetView.DEFAULT_ACTION], "fed: stand0")
	view.hungry = true
	view.tick(30)
	assert_eq(_shown(view), view.data.animations[PetView.HUNGRY_ACTION], "hungry while standing")
	movement.move_action = MoveAction.make(MoveAction.WALK, true)
	view.tick(30)
	assert_eq(_shown(view), view.data.animations[&"move"], "walking looks normal")


## RE 2026-10-28 (pets.md "Drawing" 1): while the owner climbs, the pet draws 3 in front of them without its name tag,
## hidden for its first 120 ms; off the ladder it's back on its own.
func test_the_pet_rides_on_a_climbing_owners_back() -> void:
	var space: PhysicalSpace = Helpers.space_of(Helpers.HENESYS)
	var view: PetView = _make(MovementController.new(space))
	var climber := MovementController.new(space)
	view.owner_movement = climber
	view.tick(30)
	assert_false(view.is_on_back())
	climber.ladder_rope = LadderRopeData.new()
	view.tick(30)
	assert_true(view.is_on_back())
	assert_eq(view.get_meta(LifeDrawOrder.RELATIVE_Z_META), PetView.BACK_RELATIVE_Z, "in front of the owner")
	assert_false(view.name_tag.visible, "no name tag")
	assert_false(view.get_node(^"Body").visible, "hidden while the warp plays")
	for tick: int in 4:
		view.tick(30)
	assert_true(view.get_node(^"Body").visible, "shown after 120 ms")
	climber.ladder_rope = null
	view.tick(30)
	assert_false(view.is_on_back())
	assert_false(view.has_meta(LifeDrawOrder.RELATIVE_Z_META))
	assert_true(view.name_tag.visible)
