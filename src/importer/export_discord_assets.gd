## Exports the Discord Rich Presence art assets ([DiscordAssets]) as PNGs to upload to the Developer Portal
## application (Rich Presence → Art Assets; the file name without ".png" is the asset key):
## [br]- "mark_<name>": every MapHelper map mark, the minimap's (e.g. mark_henesys)
## [br]- "world_<id>": every login world button, "world_default" for the unnamed-world one
## [br]- "cash_shop": the status bar's Cash Shop button; "login" and "maple" (the fallback): the game icon
## [br]A <key>.png in the repository's discord/source replaces the converted image of that key.
## [br]Each is scaled up by a whole factor (nearest) and centered on a transparent 512 × 512 square, so the
## pixel art stays sharp when Discord shrinks it.
## godot --headless --path <project> --script res://importer/export_discord_assets.gd -- [output folder]
## The output folder defaults to the repository's discord/assets.
extends SceneTree

const SIZE: int = 512
const DEFAULT_OUTPUT: String = "res://../discord/assets"
## Hand-made icons that replace the converted ones of the same key (e.g. a square world emblem).
const SOURCE: String = "res://../discord/source"
const ICON: String = "res://icon.png"
## The converted assets the game runs on (LoginStage.asset_root).
const ASSET_ROOT: String = "res://assets_cw"


func _initialize() -> void:
	Assets.root = ASSET_ROOT
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var output: String = ProjectSettings.globalize_path(arguments[0] if not arguments.is_empty() else DEFAULT_OUTPUT)
	output = output.simplify_path()
	DirAccess.make_dir_recursive_absolute(output)
	var count: int = 0
	var helper: UiLayoutData = Assets.ui_layout(DiscordAssets.MAP_HELPER)
	if helper == null:
		push_error("MapHelper isn't converted.")
	else:
		for path: String in helper.canvases:
			if path.get_base_dir() == "mark":
				count += _save(_image_of(helper.get_canvas(path)), output, DiscordAssets.mark_key(path.get_file()))
	var art: UiLayoutData = Assets.ui_layout(DiscordAssets.LOGIN_ART)
	if art == null:
		push_error("The login art isn't converted.")
	else:
		for path: String in art.animations:
			if path.begins_with(DiscordAssets.WORLD_PREFIX) and path.ends_with("/normal"):
				var world: String = path.trim_prefix(DiscordAssets.WORLD_PREFIX).get_slice("/", 0)
				if world.is_valid_int():
					count += _save(
						_first_frame(art.get_animation(path)),
						output,
						DiscordAssets.world_key(world.to_int()),
					)
	var status_bar: UiLayoutData = Assets.ui_layout("StatusBar")
	if status_bar != null:
		var normal: Variant = status_bar.get_button("button:CashShop").get("normal")
		if normal is SpriteAnimationData:
			count += _save(_first_frame(normal), output, DiscordAssets.CASH_SHOP)
		else:
			push_warning("No Cash Shop button art.")
	var icon: Texture2D = load(ICON) as Texture2D
	if icon != null:
		count += _save(icon.get_image(), output, DiscordAssets.LOGIN)
		count += _save(icon.get_image(), output, DiscordAssets.FALLBACK)
	# Hand-made replacements (<key>.png at their original size) win over the converted art.
	var replaced: int = 0
	var source: String = ProjectSettings.globalize_path(SOURCE).simplify_path()
	if DirAccess.dir_exists_absolute(source):
		for file: String in DirAccess.get_files_at(source):
			if file.get_extension() == "png":
				replaced += _save(Image.load_from_file(source.path_join(file)), output, file.get_basename())
	print("Exported %d Discord assets (%d from discord/source) to %s" % [count, replaced, output])
	quit(0)


static func _first_frame(animation: SpriteAnimationData) -> Image:
	if animation == null or animation.frames.is_empty():
		return null
	return _image_of(animation.frames[0])


static func _image_of(sprite: SpriteData) -> Image:
	if sprite == null or sprite.texture == null:
		return null
	return sprite.texture.get_image()


## Saves [param source] scaled onto the square as <key>.png; 1 when saved.
static func _save(source: Image, output: String, key: String) -> int:
	if source == null or source.is_empty():
		push_warning("No image for %s." % key)
		return 0
	var image: Image = source.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	@warning_ignore("integer_division")
	var factor: int = maxi(1, SIZE / maxi(image.get_width(), image.get_height()))
	image.resize(image.get_width() * factor, image.get_height() * factor, Image.INTERPOLATE_NEAREST)
	var square: Image = Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	@warning_ignore("integer_division")
	var at := Vector2i((SIZE - image.get_width()) / 2, (SIZE - image.get_height()) / 2)
	square.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), at)
	var error: Error = square.save_png(output.path_join(key + ".png"))
	if error != OK:
		push_error("Couldn't save %s (%s)." % [key, error_string(error)])
		return 0
	return 1
