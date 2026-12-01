## The screen shown instead of the game when the converted client data isn't there ([AssetCheck]).
##
## It deliberately uses Godot's own font and theme: the game's fonts are themselves converted, so a screen
## that explains missing assets cannot rely on them.
class_name MissingAssetsScreen
extends CanvasLayer

const SCENE: String = "res://ui/missing_assets.tscn"

const REASON: NodePath = ^"Margin/Box/Reason"


## The screen, with [param report] ([method AssetCheck.report]) as its body.
static func make(report: String) -> MissingAssetsScreen:
	var screen: MissingAssetsScreen = (load(SCENE) as PackedScene).instantiate()
	screen.set_report(report)
	return screen


func set_report(report: String) -> void:
	(get_node(REASON) as Label).text = report
