## Draws the game world at its resolution's world size and stretches it smoothly over the window, like Classic
## World above 1366x768 (autoload "ScreenScaler"). The running scene moves into [member world_viewport]; the
## window itself keeps its full size, so a UI added to it later is drawn at the full resolution.
##
## In debug builds the "cycle_resolution" action steps through [constant ScreenResolution.RESOLUTIONS] when no game
## key takes it. It also holds the game's cursor ([member cursor]), drawn above everything.
class_name ScreenScalerNode
extends Node

## The resolution (and so the world size) changed.
signal resolution_changed

## Drawn below anything else added to the window.
const VIEW_LAYER: int = -100
## Closing the game freezes the last frame and fades it to black over this long, then exits (the user, live
## 2026-10-27; 1000 ms felt too long, 500 ms tried 2026-10-28).
const QUIT_FADE_MS: float = 500.0
## Frames to wait after a window mode change before fitting the window again.
const REFIT_FRAMES: int = 3

## Where the world is drawn, at [member ScreenResolution.world_size].
var world_viewport: SubViewport
## The game's cursor (null headless).
var cursor: GameCursor

## When Enter (either one) last went down (Time.get_ticks_msec), polled every frame before the scene's nodes, so a
## press a window took still counts ([method NoticeDialog.answers_held_enter]).
var enter_down_ms: int = 0

var _view: TextureRect
var _quitting: bool = false
var _enter_held: bool = false


## The autoload, or null where it isn't loaded.
static func of(node: Node) -> ScreenScalerNode:
	return node.get_node_or_null(^"/root/ScreenScaler") as ScreenScalerNode


func _process(_delta: float) -> void:
	var held: bool = Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)
	if held and not _enter_held:
		enter_down_ms = Time.get_ticks_msec()
	_enter_held = held


func _ready() -> void:
	# The window's close button fades out first too ([method quit_game]); the nodes still get the close request.
	get_tree().auto_accept_quit = false
	ScreenResolution.use(ScreenResolution.get_configured())
	# The options load at launch: the volumes before the login music, the saved display below.
	var options: GameOptions = GameOptions.get_options()
	if DisplayServer.get_name() == "headless":
		return
	if ScreenResolution.is_fullscreen_configured():
		get_tree().root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	_fit_screen()
	# The saved resolution, window mode and V-Sync, once the world view exists.
	options.apply_display.call_deferred()
	cursor = GameCursor.new()
	cursor.name = &"Cursor"
	add_child(cursor)
	_take_scene.call_deferred()


## Ends the game: the last frame freezes and fades to black over [constant QUIT_FADE_MS], then the process quits
## (headless at once).
func quit_game() -> void:
	if _quitting:
		return
	_quitting = true
	var tree: SceneTree = get_tree()
	if DisplayServer.get_name() == "headless":
		tree.quit()
		return
	var fade := ScreenFade.new()
	fade.name = &"QuitFade"
	tree.root.add_child(fade)
	fade.freeze(tree.root.get_texture().get_image())
	var tween: Tween = fade.create_tween()
	tween.tween_method(
		func(brightness: float) -> void:
			fade.set_brightness(int(brightness)),
		float(ScreenFade.MAX_BRIGHTNESS),
		0.0,
		QUIT_FADE_MS / 1000.0,
	)
	tween.tween_callback(tree.quit)


## Focus in and out of the game's window: the "Mute while unfocused" option follows it; the close button ends the
## game through [method quit_game].
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		Sfx.window_focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		Sfx.apply_buses()


func _input(event: InputEvent) -> void:
	# Alt + Enter switches between windowed and full screen while the Options window allows it (ui-windows.md 73a).
	var key := event as InputEventKey
	var alt_enter: bool = (
		key != null and key.pressed and not key.echo and key.alt_pressed and key.keycode in [KEY_ENTER, KEY_KP_ENTER]
	)
	if alt_enter and GameOptions.get_options().is_on(GameOptions.WINDOWED_HOTKEY):
		var options: GameOptions = GameOptions.get_options()
		options.set_value(GameOptions.FULLSCREEN, 0 if options.is_on(GameOptions.FULLSCREEN) else 1)
		options.apply_display()
		options.save()
		get_viewport().set_input_as_handled()
		return
	if world_viewport == null:
		return
	# Mouse events go to the world only when the UI didn't take them (_unhandled_input).
	if not event is InputEventMouse:
		world_viewport.push_input(event)


## A mouse event the UI left (a click on an NPC): handed to the world in the world view's pixels.
func _unhandled_input(event: InputEvent) -> void:
	if world_viewport == null or not event is InputEventMouse:
		return
	var to_world := Vector2(world_viewport.size) / get_viewport().get_visible_rect().size
	world_viewport.push_input(event.xformed_by(Transform2D.IDENTITY.scaled(to_world)), true)


## The debug-only resolution key ("cycle_resolution"), after the game's keys had their go: a key the character's
## key map binds (F10 opens the Shortcut menu by default) keeps its binding. The step goes through [GameOptions],
## so the Options window shows it (not saved).
func _unhandled_key_input(event: InputEvent) -> void:
	if world_viewport == null or not OS.is_debug_build() or not event.is_action_pressed(&"cycle_resolution"):
		return
	if _is_game_key(event as InputEventKey):
		return
	var options: GameOptions = GameOptions.get_options()
	var next: Vector2i = ScreenResolution.get_next(ScreenResolution.resolution)
	options.set_value(GameOptions.RESOLUTION, ScreenResolution.RESOLUTIONS.find(next))
	options.apply_display()
	get_viewport().set_input_as_handled()


## Whether a [KeyRouter] in play binds [param key]'s physical key.
func _is_game_key(key: InputEventKey) -> bool:
	for router: Node in get_tree().get_nodes_in_group(KeyRouter.GROUP):
		if (router as KeyRouter).is_key_bound(key):
			return true
	return false


## Adds [param layer] (a HUD) to the window, drawn at the window's own pixels over the world view (which may not
## exist yet: the main scene's HUD arrives before the deferred take-over). Returns false when there is no world
## view at all (headless), so the caller keeps it itself.
func add_ui(layer: CanvasLayer) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	add_child(layer)
	return true


## Switches to [param new_resolution]: the world view takes its world size and the window its size (kept
## within the screen).
func set_resolution(new_resolution: Vector2i) -> void:
	ScreenResolution.use(new_resolution)
	if world_viewport != null:
		world_viewport.size = ScreenResolution.world_size
		_fit_window()
		_set_view_filter()
	_fit_screen()
	print(
		"resolution %dx%d, world %dx%d"
		% [new_resolution.x, new_resolution.y, ScreenResolution.world_size.x, ScreenResolution.world_size.y]
	)
	resolution_changed.emit()


## Moves the running scene into the world viewport and shows that viewport over the whole window.
func _take_scene() -> void:
	var scene: Node = get_tree().current_scene
	world_viewport = SubViewport.new()
	world_viewport.name = &"World"
	world_viewport.size = ScreenResolution.world_size
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_viewport.handle_input_locally = true
	# A SubViewport filters linearly by default, which blurs sprites at half-pixel positions.
	world_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(world_viewport)
	if scene != null:
		scene.reparent(world_viewport)
	var layer := CanvasLayer.new()
	layer.layer = VIEW_LAYER
	add_child(layer)
	_view = TextureRect.new()
	_view.texture = world_viewport.get_texture()
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_set_view_filter()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_view)
	_fit_window()


## The world view stretches smoothly, except at a whole multiple of its size (2732x1536 shows 1366x768 at exactly
## 2x), where CW scales its pixels sharply.
func _set_view_filter() -> void:
	var resolution: Vector2i = ScreenResolution.resolution
	var world: Vector2i = ScreenResolution.world_size
	var whole: bool = (
		resolution.x % world.x == 0 and resolution.y % world.y == 0 and resolution.x * world.y == resolution.y * world.x
	)
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if whole else CanvasItem.TEXTURE_FILTER_LINEAR


## Fullscreen: the game is drawn at the resolution and stretched over the screen (as CW draws 2732x1536 on a 4K
## screen), so the HUD and world see the resolution, not the screen's size.
func _fit_screen() -> void:
	var window: Window = get_tree().root
	if window.mode != Window.MODE_FULLSCREEN and window.mode != Window.MODE_EXCLUSIVE_FULLSCREEN:
		window.content_scale_size = Vector2i.ZERO
		return
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size = ScreenResolution.resolution


## Fits the window again after the OS has applied a window mode change (it restores its own rectangle a frame or
## two later; [constant REFIT_FRAMES]).
func refit_window_later() -> void:
	for frame: int in REFIT_FRAMES:
		await get_tree().process_frame
	_fit_window()
	resolution_changed.emit()


## Sizes a windowed game to the resolution, as far as the screen allows, and centers it. A resolution the size of
## the screen (or larger) takes the whole screen in a borderless window, over the taskbar (the user, 2026-10-27).
func _fit_window() -> void:
	var window: Window = get_tree().root
	if window.mode != Window.MODE_WINDOWED:
		return
	var screen := Rect2i(
		DisplayServer.screen_get_position(window.current_screen),
		DisplayServer.screen_get_size(window.current_screen),
	)
	var covers: bool = (
		ScreenResolution.resolution.x >= screen.size.x and ScreenResolution.resolution.y >= screen.size.y
	)
	window.borderless = covers
	if covers:
		window.size = screen.size
		window.position = screen.position
		return
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(window.current_screen)
	var size := Vector2i(
		mini(ScreenResolution.resolution.x, usable.size.x),
		mini(ScreenResolution.resolution.y, usable.size.y),
	)
	window.size = size
	@warning_ignore("integer_division")
	window.position = usable.position + (usable.size - size) / 2
