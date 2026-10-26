## SpriteData, SpriteAnimationData, SpriteAnimationSetData and DamageNumberData lookups (core/),
## plus the converted CW damage number sets (Effect/BasicEff.img's digit sets).
extends "res://test/fixtures/cw_test.gd"


func make_frame(delay: int) -> SpriteData:
	var frame := SpriteData.new()
	frame.delay = delay
	return frame


func test_sprite_defaults_and_properties() -> void:
	var sprite := SpriteData.new()
	assert_eq(sprite.delay, 100, "a canvas without delay shows 100 ms")
	sprite.properties = { "a0": 255 }
	assert_eq(sprite.get_property("a0"), 255)
	assert_eq(sprite.get_property("a1", 7), 7)
	assert_null(sprite.get_property("z"))


func test_animation_duration_sums_frame_delays() -> void:
	var animation := SpriteAnimationData.new()
	assert_eq(animation.get_duration(), 0)
	animation.frames = [make_frame(120), make_frame(90), SpriteData.new()]
	assert_eq(animation.get_duration(), 310)


func test_animation_properties() -> void:
	var animation := SpriteAnimationData.new()
	animation.properties = { "zigzag": 1 }
	assert_eq(animation.get_property("zigzag"), 1)
	assert_eq(animation.get_property("repeat", 0), 0)


func test_animation_set_lookup() -> void:
	var animation_set := SpriteAnimationSetData.new()
	var animation := SpriteAnimationData.new()
	animation_set.animations = { "sword1": animation }
	assert_same(animation_set.get_animation("sword1"), animation)
	assert_null(animation_set.get_animation("mace1"))


func test_damage_number_lookups_are_bounded() -> void:
	var data := DamageNumberData.new()
	var zero: SpriteData = make_frame(0)
	data.digits = { "NoRed1": [zero] }
	assert_same(data.get_digit("NoRed1", 0), zero)
	assert_null(data.get_digit("NoRed1", 1))
	assert_null(data.get_digit("NoRed1", -1))
	assert_null(data.get_digit("NoBlue1", 0))
	assert_null(data.get_miss("NoRed1"))
	assert_null(data.get_guard("NoRed1"))


func test_cw_damage_numbers_are_converted() -> void:
	var data: DamageNumberData = Assets.damage_numbers()
	assert_not_null(data)
	if data == null:
		return
	for digit_set: String in [
		"NoRed0",
		"NoRed1",
		"NoBlue0",
		"NoBlue1",
		"NoViolet0",
		"NoViolet1",
		"NoCri0",
		"NoCri1",
	]:
		for digit: int in 10:
			assert_not_null(data.get_digit(digit_set, digit), "%s %d" % [digit_set, digit])
		assert_null(data.get_digit(digit_set, 10))
	assert_not_null(data.critical_effect, "the critical backdrop")
	var shape: Dictionary = {
		"digits": data.digits.keys(),
		"misses": data.misses.keys(),
		"guards": data.guards.keys(),
	}
	for key: String in shape:
		(shape[key] as Array).sort()
	assert_snapshot("core/damage_number_sets", shape)
