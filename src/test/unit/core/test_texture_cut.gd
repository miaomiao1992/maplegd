## TextureCut (core/texture_cut.gd): cuts are regions of the underlying sheet and never change the
## texture they come from; standalone copies are made once per texture.
extends "res://test/fixtures/cw_test.gd"


func after_each() -> void:
	TextureCut.clear()


func make_sheet() -> ImageTexture:
	var image := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	return ImageTexture.create_from_image(image)


func make_region(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = region
	return texture


func test_cut_of_a_plain_texture_uses_it_as_the_atlas() -> void:
	var sheet: ImageTexture = make_sheet()
	var cut: AtlasTexture = TextureCut.cut(sheet, Rect2(2, 3, 4, 5))
	assert_same(cut.atlas, sheet)
	assert_eq(cut.region, Rect2(2, 3, 4, 5))


func test_cut_of_a_region_offsets_into_the_sheet() -> void:
	var sheet: ImageTexture = make_sheet()
	var sprite: AtlasTexture = make_region(sheet, Rect2(10, 4, 12, 8))
	var cut: AtlasTexture = TextureCut.cut(sprite, Rect2(1, 2, 3, 4))
	assert_same(cut.atlas, sheet, "cut on the sheet, not on the region")
	assert_eq(cut.region, Rect2(11, 6, 3, 4))
	assert_eq(sprite.region, Rect2(10, 4, 12, 8), "the source is untouched")


func test_cut_reuses_the_given_texture() -> void:
	var sheet: ImageTexture = make_sheet()
	var reuse: AtlasTexture = TextureCut.cut(sheet, Rect2(0, 0, 1, 1))
	var again: AtlasTexture = TextureCut.cut(sheet, Rect2(4, 4, 2, 2), reuse)
	assert_same(again, reuse)
	assert_eq(reuse.region, Rect2(4, 4, 2, 2))


func test_standalone_keeps_plain_textures_and_null() -> void:
	var sheet: ImageTexture = make_sheet()
	assert_same(TextureCut.standalone(sheet), sheet)
	assert_null(TextureCut.standalone(null))


func test_standalone_copies_once_per_region() -> void:
	var sprite: AtlasTexture = make_region(make_sheet(), Rect2(0, 0, 8, 8))
	var first: Texture2D = TextureCut.standalone(sprite)
	assert_not_null(first)
	assert_same(TextureCut.standalone(sprite), first, "kept")
	assert_eq(first.get_size(), Vector2(8, 8))
