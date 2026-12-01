## A map's ship (decomp/spec/field.md "Ships and instanced maps" 3; live only at Ellinia Station 010002090): it starts
## away at (x0, y) and asks the server for its state; arrive plays Sound/Object.img "Whistle" and slides it to the
## docked x over tMove seconds, leave slides it back. Assumed: a linear slide; drawn right after the backgrounds.
class_name ShipView
extends Node2D

const WHISTLE: String = "Object/Whistle"

var docked_x: int = 0
var away_x: int = 0
var move_s: float = 15.0

var _art: SpriteAnimationData
var _tween: Tween


## Sets up from map [param data]'s ship: away, at its y.
func setup(ship: Dictionary) -> void:
	docked_x = int(ship.get("x", 0))
	away_x = int(ship.get("x0", 0))
	move_s = maxf(float(ship.get("t_move", 15)), 0.0)
	position = Vector2(away_x, int(ship.get("y", 0)))
	scale.x = -1.0 if bool(ship.get("flipped", false)) else 1.0
	_art = ship.get("art") as SpriteAnimationData
	var player := SpriteAnimationPlayer.new()
	player.animation = _art
	add_child(player)


## Slides in to the dock, whistling.
func arrive() -> void:
	Sfx.play(self, WHISTLE)
	_slide(docked_x)


## Slides out to where it waits away.
func leave() -> void:
	_slide(away_x)


func _slide(target_x: int) -> void:
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"position:x", float(target_x), move_s)
