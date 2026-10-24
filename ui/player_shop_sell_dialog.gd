## The player shop's "To Sell" dialog (social.md "Player shops" 7; UI/PlayerShop.img/ToSell, 235 × 145, the labels
## baked): the count edit at (123, 34), the price at (123, 54) and the items per bundle at (123, 74), the "sell in a
## bundle" check box in (10, 93)-(101, 109). Checked, the bundle labels ("layer:bundleNum", "layer:bundlePrice") cover
## the first two and the per-bundle edit opens; unchecked, "layer:bundlePrice2" covers it (1 per bundle). Equipment
## and rechargeables sell as one bundle of the whole slot. Refused: more than owned (SP 5963), a bundle over 9999
## (SP 5961), a total over 499,999,999,999 (SP 5962).
class_name PlayerShopSellDialog
extends Control

signal confirmed(bundles: int, per_bundle: int, price: int)
signal notice_wanted(text: String)

const UI_NAME: String = "PlayerShop"
const ROOT: String = "ToSell/"
const MORE_THAN_OWNED: String = "The number of items for sale exceeds the number owned."
const BUNDLE_TOO_BIG: String = "You cannot register more than %d items at once."
const TOO_EXPENSIVE: String = "The total meso amount exceeds the limit that can be sold at one time."
const DIGITS: int = 12

## How many the slot holds, and whether it sells whole (equipment, rechargeables).
var owned: int = 1
var whole: bool = false
var _number: LineEdit
var _price: LineEdit
var _per_bundle: LineEdit
var _check: UiCheckBox
var _layers: Dictionary[String, TextureRect] = {}


static func ask(owned_count: int, sells_whole: bool) -> PlayerShopSellDialog:
	var dialog := PlayerShopSellDialog.new()
	dialog.owned = owned_count
	dialog.whole = sells_whole
	return dialog


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var layout: UiLayoutData = Assets.ui_layout(UI_NAME)
	if layout == null:
		return
	var background: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + "backgrnd")
	add_child(background)
	size = background.size
	_number = _make_edit(layout, "edit:number")
	_price = _make_edit(layout, "edit:price")
	_per_bundle = _make_edit(layout, "edit:countPerBundle")
	for layer: String in ["layer:bundleNum", "layer:bundlePrice", "layer:bundlePrice2"]:
		var rect: TextureRect = UiSceneBuilder.make_canvas(layout, ROOT + layer)
		var canvas: SpriteData = layout.get_canvas(ROOT + layer)
		if canvas != null:
			rect.position = -Vector2(canvas.origin)
		add_child(rect)
		_layers[layer] = rect
	_check = UiCheckBox.new()
	_check.position = Vector2(layout.get_vector(ROOT + "check:sellInBundle/lt"))
	_check.disabled = whole
	_check.clicked.connect(func() -> void:
		_check.checked = not _check.checked
		_refresh())
	add_child(_check)
	_number.text = str(owned if whole else 1)
	_number.editable = not whole
	_per_bundle.text = str(owned if whole else 1)
	for button_name: String in ["button:ok", "button:cancel"]:
		var button: TextureButton = UiSceneBuilder.make_button(layout, ROOT + button_name)
		Hud.add_button_sounds(button)
		add_child(button)
		button.pressed.connect(_confirm if button_name == "button:ok" else queue_free)
	_price.grab_focus.call_deferred()
	_refresh()


func _make_edit(layout: UiLayoutData, key: String) -> LineEdit:
	var lt := Vector2(layout.get_vector(ROOT + key + "/lt"))
	var rb := Vector2(layout.get_vector(ROOT + key + "/rb"))
	var edit: LineEdit = RoomChatLog.make_input(DIGITS)
	edit.position = lt
	edit.custom_minimum_size = Vector2.ZERO
	add_child(edit)
	edit.size = rb - lt
	edit.text_changed.connect(func(text: String) -> void:
		var digits: String = ""
		for character: String in text:
			if character >= "0" and character <= "9":
				digits += character
		if digits != text:
			edit.text = digits
			edit.caret_column = digits.length())
	return edit


func _refresh() -> void:
	var bundled: bool = _check.checked and not whole
	_layers["layer:bundleNum"].visible = bundled
	_layers["layer:bundlePrice"].visible = bundled
	_layers["layer:bundlePrice2"].visible = not bundled
	_per_bundle.editable = bundled
	if not bundled and not whole:
		_per_bundle.text = "1"


func _confirm() -> void:
	var bundles: int = int(_number.text) if not _number.text.is_empty() else 0
	var per_bundle: int = int(_per_bundle.text) if not _per_bundle.text.is_empty() else 1
	var price: int = int(_price.text) if not _price.text.is_empty() else 0
	if whole:
		bundles = 1
		per_bundle = owned
	if bundles <= 0 or price <= 0:
		return
	if bundles * per_bundle > owned:
		notice_wanted.emit(MORE_THAN_OWNED)
		return
	if not whole and per_bundle > ServerPlayerShops.MAX_PER_BUNDLE:
		notice_wanted.emit(BUNDLE_TOO_BIG % ServerPlayerShops.MAX_PER_BUNDLE)
		return
	if bundles * price > ServerPlayerShops.MAX_TOTAL_PRICE:
		notice_wanted.emit(TOO_EXPENSIVE)
		return
	confirmed.emit(bundles, per_bundle, price)
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()
