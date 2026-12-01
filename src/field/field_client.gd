## A part of the field's client side (parties, trade, pets, the Cash Shop…): it reaches the field and its HUD, sends
## to the server through the field, registers the server messages it handles with the field's [MessageRouter] and
## hears about map changes. The field makes its parts in [method Field._add_hud], registers them in a fixed order
## and calls the lifecycle hooks at the same points for all of them; each part's tick stays where the field calls
## it.
class_name FieldClient
extends RefCounted

var field: Field
var hud: Hud


func _init(owner: Field) -> void:
	field = owner
	hud = owner.hud


## Sends [param message] to the server (nothing without a connection).
func send(message: Dictionary) -> void:
	field.send(message)


## Registers this part's message handlers with [param router].
func register(_router: MessageRouter) -> void:
	pass


## Connects this part to the HUD's windows (once, when the field builds its HUD).
func bind_hud() -> void:
	pass


## The character is leaving its map (the next one loads right after).
func on_map_left() -> void:
	pass


## The character entered a map (it has loaded and the server was told).
func on_map_entered() -> void:
	pass


## Whether [param name_text] is on the character's blacklist (its invites are declined without a notice, its lines
## dropped).
func is_blacklisted(name_text: String) -> bool:
	return field.buddy_client != null and field.buddy_client.is_blacklisted(name_text)
