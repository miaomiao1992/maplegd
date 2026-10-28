## PetView (life/pet_view.gd): the action its movement picks, and the hungry look (pets.md "Hunger" 2a: a hungry pet
## standing still plays "hungry" instead of stand0; moving it walks as usual).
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
