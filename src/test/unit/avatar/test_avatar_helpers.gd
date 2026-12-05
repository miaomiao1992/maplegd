## Pure avatar helpers: ColorMix ids and 4-bit blending, Dye detection,
## tooltip lines, seeded random dyes and per-pixel recoloring, and the
## FaceExpression timeline on a real CW face (global randi seeded).
extends "res://test/fixtures/cw_test.gd"

## Blink, the resting face of every CW face.
const FACE_ID: int = 20000


func after_all() -> void:
	randomize()


func test_color_mix_ids() -> void:
	var mixed: int = ColorMix.make(30030, 5, 40)
	assert_eq(mixed, 30030540)
	assert_true(ColorMix.is_mixed(mixed))
	assert_false(ColorMix.is_mixed(30030))
	assert_eq(ColorMix.get_base(mixed), 30030)
	assert_eq(ColorMix.get_base(30030), 30030)
	assert_eq(ColorMix.get_ratio(mixed), 40)
	assert_eq(ColorMix.get_ratio(30030), 0)
	assert_eq(ColorMix.get_mix_id(mixed), 30035, "hair: last digit")
	assert_eq(ColorMix.make(30030, 5, 0), 30030501, "ratio clamped to 1..99")
	assert_eq(ColorMix.make(30030, 5, 120), 30030599)


func test_color_mix_faces_use_the_hundreds_digit() -> void:
	var mixed: int = ColorMix.make(20100, 3, 50)
	assert_true(ColorMix.is_face(20100))
	assert_false(ColorMix.is_face(30000))
	assert_eq(ColorMix.get_mix_id(mixed), 20300)


func test_color_mix_blends_on_four_bits() -> void:
	var base := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	base.set_pixel(0, 0, Color8(255, 0, 34, 255))
	base.set_pixel(1, 0, Color8(17, 136, 255, 128))
	var mix := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	mix.set_pixel(0, 0, Color8(0, 255, 34, 200))
	mix.set_pixel(1, 0, Color8(255, 0, 0, 255))
	var blended: Texture2D = ColorMix.blend(
		ImageTexture.create_from_image(base),
		ImageTexture.create_from_image(mix),
		30,
	)
	var image: Image = blended.get_image()
	var pixels: Array = []
	for x: int in 2:
		var color: Color = image.get_pixel(x, 0)
		pixels.append([color.r8, color.g8, color.b8, color.a8])
	# 15 * 0.7 = 10.5 -> 10 * 17 = 170; the alpha is the mix's.
	assert_eq(pixels[0], [170, 68, 34, 200])
	assert_snapshot("avatar/color_mix_blend", pixels)


func test_color_mix_keeps_the_base_for_other_sizes() -> void:
	var base := ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RGBA8))
	var mix := ImageTexture.create_from_image(Image.create(3, 2, false, Image.FORMAT_RGBA8))
	assert_eq(ColorMix.blend(base, mix, 50), base)
	assert_eq(ColorMix.blend(base, null, 50), base)


func test_dye_detection() -> void:
	assert_false(Dye.is_dyed({ }))
	assert_false(Dye.is_dyed({ "range": 0, "tone": 0, "chroma": 100, "brightness": 100 }))
	assert_true(Dye.is_dyed({ "tone": 1 }))
	assert_true(Dye.is_dyed({ "chroma": 99 }))
	assert_true(Dye.is_dyed({ "brightness": 101 }))
	assert_eq(Dye.of({ "dye": { "tone": 5 } }), { "tone": 5 })
	assert_eq(Dye.of({ "dye": { "tone": 0 } }), { }, "a neutral dye is none")
	assert_eq(Dye.of({ "dye": 7 }), { })
	assert_eq(Dye.of({ }), { })


## The item and the effect dye live side by side in an entry's data, and only the Weapon Effect Prism's carries
## the weapon-effect flag (items.md 10 "Storage": CW's two dwords and their target bits).
func test_the_effect_dye_sits_beside_the_item_dye() -> void:
	var data: Dictionary = { Dye.DATA_KEY: { "tone": 5 }, Dye.EFFECT_KEY: { "tone": 9, Dye.FLAGS_KEY: 6 } }
	assert_eq(Dye.of(data), { "tone": 5 })
	assert_eq(Dye.effect_of(data), { "tone": 9, Dye.FLAGS_KEY: 6 })
	assert_eq(Dye.effect_of({ }), { })
	assert_eq(Dye.effect_of({ Dye.EFFECT_KEY: { "tone": 0 } }), { }, "a neutral effect dye is none")
	assert_true(Dye.is_weapon_effect({ Dye.FLAGS_KEY: Dye.FLAG_ITEM_EFFECT | Dye.FLAG_WEAPON_EFFECT }))
	assert_false(Dye.is_weapon_effect({ Dye.FLAGS_KEY: Dye.FLAG_ITEM_EFFECT }), "an item effect is not a weapon one")
	assert_false(Dye.is_weapon_effect({ "tone": 5 }))


## Each mode says which of the two dyes a use writes and which it leaves alone (items.md 10 "Mode -> the dye
## dwords").
func test_a_mode_decides_which_dye_is_written() -> void:
	var picked: Dictionary = { "range": 1, "tone": 30, "chroma": 110, "brightness": 90 }
	var dye: Dictionary = { "tone": 5 }
	var effect: Dictionary = { "tone": 9, Dye.FLAGS_KEY: 6 }
	assert_eq(
		Dye.apply_mode(0, picked, dye, effect),
		{ Dye.DATA_KEY: picked, Dye.EFFECT_KEY: effect },
		"the legacy form: one unflagged dye for the item and its effect",
	)
	assert_eq(
		Dye.apply_mode(1, picked, dye, effect),
		{ Dye.DATA_KEY: Dye.flagged(picked, Dye.FLAG_ITEM), Dye.EFFECT_KEY: effect },
		"the weapon-effect dye is kept",
	)
	assert_eq(
		Dye.apply_mode(2, picked, dye, effect),
		{
			Dye.DATA_KEY: Dye.flagged(picked, Dye.FLAG_ITEM),
			Dye.EFFECT_KEY: Dye.flagged(picked, Dye.FLAG_ITEM_EFFECT),
		},
		"types 1 and 3 dye the item and its effect",
	)
	assert_eq(
		Dye.apply_mode(3, picked, dye, effect),
		{
			Dye.DATA_KEY: dye,
			Dye.EFFECT_KEY: Dye.flagged(picked, Dye.FLAG_ITEM_EFFECT | Dye.FLAG_WEAPON_EFFECT),
		},
		"type 4 dyes the effect alone",
	)
	assert_eq(Dye.apply_mode(4, picked, dye, effect), Dye.apply_mode(2, picked, dye, effect), "a re-dye")


func test_a_dye_is_clamped_into_range() -> void:
	assert_eq(
		Dye.clamped({ "range": 9, "tone": 400, "chroma": 0, "brightness": 500 }),
		{ "range": 6, "tone": 359, "chroma": 1, "brightness": 199 },
	)
	assert_eq(
		Dye.clamped({ "range": -1, "tone": -5, Dye.FLAGS_KEY: 3 }),
		{ "range": 0, "tone": 0, "chroma": 100, "brightness": 100, Dye.FLAGS_KEY: 3 },
		"what is missing is neutral, and flags are kept",
	)
	assert_false(Dye.clamped({ }).has(Dye.FLAGS_KEY), "no flags, no key")


## The picker opens on the dye the item already carries, or on the All range's neutral when it has none.
func test_the_picker_starts_on_the_items_own_color() -> void:
	var neutral: Dictionary = { "range": 0, "tone": 0, "chroma": 100, "brightness": 100 }
	assert_eq(PalettePickerWindow.starting_dye({ }), neutral)
	assert_eq(
		PalettePickerWindow.starting_dye({ "range": 2, "tone": 44, "chroma": 7, Dye.FLAGS_KEY: 1 }),
		{ "range": 2, "tone": 44, "chroma": 7, "brightness": 100 },
		"the flags stay behind: the sliders hold the color alone",
	)


func test_dye_tooltip_line() -> void:
	var dye: Dictionary = { "range": 0, "tone": 177, "chroma": 67, "brightness": 70 }
	assert_eq(Dye.describe(dye), "All Color Series, Tone: +177, Chroma: -33, Brightness: -30")
	assert_eq(
		Dye.describe({ "range": 9 }),
		"Magenta Color Series, Tone: +0, Chroma: +0, Brightness: +0",
		"range clamped",
	)


func test_seeded_random_dye() -> void:
	var source := RandomNumberGenerator.new()
	source.seed = 1234
	var dyes: Array = []
	for index: int in 5:
		var dye: Dictionary = Dye.random(source)
		assert_eq(dye["range"], 0)
		assert_between(int(dye["tone"]), 0, 359)
		assert_between(int(dye["chroma"]), 1, 199)
		assert_between(int(dye["brightness"]), 1, 199)
		dyes.append(dye)
	assert_snapshot("avatar/random_dyes", dyes)


func test_recolor_pixel_table() -> void:
	var pixels: Array[Color] = [
		Color8(255, 0, 0, 255),
		Color8(0, 128, 255, 255),
		Color8(200, 200, 200, 128),
		Color8(34, 170, 68, 255),
		Color8(0, 0, 0, 255),
	]
	var dyes: Array[Dictionary] = [
		{ "range": 0, "tone": 120, "chroma": 100, "brightness": 100 },
		{ "range": 0, "tone": 0, "chroma": 50, "brightness": 100 },
		{ "range": 0, "tone": 0, "chroma": 177, "brightness": 100 },
		{ "range": 0, "tone": 0, "chroma": 100, "brightness": 40 },
		{ "range": 0, "tone": 200, "chroma": 150, "brightness": 160 },
		{ "range": 1, "tone": 90, "chroma": 100, "brightness": 100 },
		{ "range": 3, "tone": 90, "chroma": 100, "brightness": 100 },
	]
	var table: Array = []
	for dye: Dictionary in dyes:
		var row: Array = []
		for pixel: Color in pixels:
			var result: Color = Dye.recolor_pixel(pixel, dye)
			row.append([result.r8, result.g8, result.b8, result.a8])
			if not (dye["range"] > 0 and result == pixel):
				assert_eq(result.r8 % 17, 0, "4 bits a channel")
			assert_eq(result.a8, pixel.a8, "alpha kept")
		table.append(row)
	# Red rotated by 120 degrees turns green.
	assert_eq(table[0][0], [0, 255, 0, 255])
	# The red range leaves green pixels alone.
	assert_eq(table[5][3], [34, 170, 68, 255])
	assert_snapshot("avatar/dye_recolor_table", table)


func test_recolor_leaves_undyed_textures() -> void:
	var texture := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	assert_eq(Dye.recolor(texture, { }), texture)
	var image := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color8(255, 0, 0, 255))
	image.set_pixel(1, 0, Color8(255, 0, 0, 0))
	var dyed: Texture2D = Dye.recolor(ImageTexture.create_from_image(image), { "tone": 120 })
	assert_eq(dyed.get_image().get_pixel(0, 0), Color8(0, 255, 0, 255))
	assert_eq(dyed.get_image().get_pixel(1, 0).a8, 0, "transparent pixels skipped")


func test_look_entry_carries_the_dye() -> void:
	assert_eq(EquipSlots.look_entry([1040002, 1, { }]), ["Coat", 1040002])
	assert_eq(EquipSlots.look_entry([1040002, 1, { "dye": { "tone": 30 } }]), ["Coat", 1040002, { "tone": 30 }])
	assert_eq(EquipSlots.look_entry([1302000, 1]), ["Weapon", 1302000])


func test_face_expression_rests_then_blinks() -> void:
	seed(42)
	var face: AvatarPartData = Assets.avatar_part("Face", FACE_ID)
	assert_not_null(face)
	var expression := FaceExpression.new()
	assert_eq(expression.get_action_name(), &"blink")
	var timeline: Array = []
	for tick: int in 400:
		if expression.advance(30, face):
			timeline.append([tick, expression.expression, expression.frame_index])
	assert_gt(timeline.size(), 0, "blinked within 12 s")
	assert_snapshot("avatar/face_rest_timeline", timeline)


func test_face_expression_runs_its_length_then_rests() -> void:
	seed(7)
	var face: AvatarPartData = Assets.avatar_part("Face", FACE_ID)
	var expression := FaceExpression.new()
	expression.set_expression(2, 300, face)
	assert_eq(expression.get_action_name(), &"smile")
	for tick: int in 10:
		expression.advance(30, face)
	assert_eq(expression.expression, 2, "300 ms not over")
	expression.advance(30, face)
	assert_eq(expression.expression, FaceExpression.REST)
	expression.set_expression(99, 100, face)
	assert_eq(expression.expression, FaceExpression.REST, "unknown numbers are ignored")


## A one-pass expression (duration −1) lasts FaceExpression.ONE_PASS_MS: CW's faces carry no delays, and live
## emotes last 5 s.
func test_face_expression_default_length_is_one_pass() -> void:
	seed(7)
	var face: AvatarPartData = Assets.avatar_part("Face", FACE_ID)
	var total: int = FaceExpression.ONE_PASS_MS
	var expression := FaceExpression.new()
	expression.set_expression(FaceExpression.HIT, -1, face)
	var ticks: int = 0
	while expression.expression == FaceExpression.HIT and ticks < 1000:
		expression.advance(10, face)
		ticks += 1
	assert_eq(ticks, floori(total / 10.0) + 1)


## Avatar.implicit_parts (avatar.md 4): the default coat without a coat or
## overall, the default pants without pants or an overall, and bare hands
## without a weapon.
func test_implicit_parts() -> void:
	var underwear: Array = [
		["Coat", Avatar.DEFAULT_COAT],
		["Pants", Avatar.DEFAULT_PANTS],
		["Weapon", Avatar.BAREHANDS],
	]
	assert_eq(Avatar.implicit_parts([]), underwear)
	assert_eq(Avatar.implicit_parts([["Cap", 1002000]]), underwear, "a cap implies nothing")
	assert_eq(Avatar.implicit_parts([["Coat", 1040002], ["Weapon", 1302000]]), [["Pants", Avatar.DEFAULT_PANTS]])
	assert_eq(Avatar.implicit_parts([["Longcoat", 1050000]]), [["Weapon", Avatar.BAREHANDS]], "an overall covers both")
	assert_eq(Avatar.implicit_parts([["Pants", 1060002], ["Coat", 1040002], ["Weapon", 1302000]]), [])
