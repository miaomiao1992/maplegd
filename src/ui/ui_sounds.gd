## The UI sounds (decomp/spec/audio.md 10): every button plays BtMouseOver when the cursor enters it while it is
## enabled and BtMouseClick when it is pressed. [method watch] hooks the scene tree's node_added once and never lets
## go, so a button added anywhere later gets its sounds: the login stage and the HUD both call it, and the hook
## outlives the login → field handoff (B5). Each button gets its sounds once ([constant META]), so nothing sounds
## twice.
class_name UiSounds
extends RefCounted

const OVER: String = "UI/BtMouseOver"
const CLICK: String = "UI/BtMouseClick"
## Set on a button that has its sounds, or that must stay silent (a [UiTab] has only the tab sound).
const META: StringName = &"ui_sounds"


## Hooks [param tree] (once) and gives the buttons already in it their sounds.
static func watch(tree: SceneTree) -> void:
	if tree == null or tree.node_added.is_connected(add_to):
		return
	tree.node_added.connect(add_to)
	for button: Node in tree.root.find_children("*", "BaseButton", true, false):
		add_to(button)


## Gives [param node], when it's a button, the UI sounds (once per button).
static func add_to(node: Node) -> void:
	var button := node as BaseButton
	if button == null or button.has_meta(META):
		return
	button.set_meta(META, true)
	button.mouse_entered.connect(
		func() -> void:
			if not button.disabled:
				Sfx.play(button, OVER),
	)
	button.pressed.connect(
		func() -> void:
			Sfx.play(button, CLICK),
	)
