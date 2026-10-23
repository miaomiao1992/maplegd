## Plays sound effects ([method Assets.sound] names such as "Game/LevelUp" or "Mob/0000003/Die"): each on its own
## short-lived player under the scene tree's root, so it outlives the node that asked for it (a dying mob, a map
## change). A minimum gap per name keeps sounds like "Game/DropItem" from piling up.
class_name Sfx
extends RefCounted

## When each gated sound last played (engine ms).
static var _last_played: Dictionary[String, int] = {}


## Plays [param sound_name] from [param node]'s tree, unless it played less than [param gap_ms] ago. Missing sounds
## are skipped quietly.
static func play(node: Node, sound_name: String, gap_ms: int = 0) -> void:
	if node == null or not node.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var now: int = Time.get_ticks_msec()
	if gap_ms > 0 and now - _last_played.get(sound_name, -gap_ms) < gap_ms:
		return
	var stream: AudioStream = Assets.sound(sound_name)
	if stream == null:
		return
	_last_played[sound_name] = now
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.finished.connect(player.queue_free)
	# Deferred, with autoplay: the root may be busy adding children (a sound asked for while a map loads).
	player.autoplay = true
	node.get_tree().root.add_child.call_deferred(player)


## The use sound of item [param item_id]: "Item/<8 digits>/Use", falling back to id / 10000 × 10000 for Use items
## without their own (items.md "Using items").
static func play_item_use(node: Node, item_id: int) -> void:
	var own: String = "Item/%08d/Use" % item_id
	@warning_ignore("integer_division")
	play(node, own if Assets.sound(own) != null else "Item/%08d/Use" % (item_id / 10000 * 10000))
