## The salon NPCs (items.md "Beauty, crates and stamps" 1-3; the Henesys hair salon Natalie 215 / Brittany 216, plastic
## surgery Denma 213 / Dr. Feeble 214, skin care Ms. Tan 217, the Kerning City hair salon Don Giovanni 413 / Andre
## 414): a menu of the coupons the NPC takes; without the coupon a refusal. A Signature coupon sends the style choice
## (the avatar dialog, the current look left out: "You already have that %s, so the item was not used." when none is
## left), a Mystery coupon asks Yes / No and picks at random; the coupon is used up, the look changes and the result
## (before / after) shows its SID_BEAUTY_RESULT text. CW's menu and refusal lines are server-side: these are v40b's
## (scripts/npc 1012103, 1012104, 1012105, 1052004, 1052005), tagged TODO_DIALOG.
class_name BeautySalonScript
extends NpcScript

## SID_BEAUTY_CHOICE_* (items.md 10): the two %s of the hair texts are "the" / the coupon's name (M).
const CHOICE_TEXTS: Dictionary[String, String] = {
	Beauty.HAIR: (
		"I can give you a fresh new hairstyle.\r\n"
		+ " %s%s can give you your choice of one of a wide variety of hairstyles."
	),
	Beauty.HAIR_COLOR: (
		"I'll put a pop of color in your hair! %s%s has many different colors to choice from. Take your time "
		+ "and select one."
	),
	Beauty.FACE: (
		"I can give you a fresh new look.\r\n" + "Using %s can give you your choice of one of a wide variety of faces."
	),
	Beauty.EYE_COLOR: (
		"I can give you a fresh new look.\r\n" + "Using %s can give you your choice of one of a wide variety of faces."
	),
	Beauty.SKIN: "Welcome. Would you like to change your skin color? Take your time to select the color you like!",
}
const ONE_CHOICE_TEXT: String = "Would you like to use %s?"
## SID_BEAUTY_RESULT_* (items.md 10).
const RESULT_TEXTS: Dictionary[String, String] = {
	"choice_hair": (
		"The operation went perfectly.\r\n"
		+ "What do you think? Don't you like it? Come by whenever you want a change. Hehe."
	),
	"choice_haircolor": (
		"Ta-da! The dye turned out perfect! Changing your hair color has given you a whole new look. Come by "
		+ "whenever you're ready for a new color."
	),
	"choice_face": "The surgery was a success! What do you think? Do you like your new look? See you next time!",
	"random_hair": (
		"What do you think? This #Cblue#%s#k is super trendy!\r\n"
		+ "This hairstyle will become a legend! Come again whenever you need me. Haha."
	),
	"random_haircolor": (
		"The dye has been applied. What do you think? Did it turn out well?\r\n"
		+ "Come by whenever you're ready for a new color. Haha."
	),
	"random_face": (
		"The surgery was a success! That trendy and sophisticated look is a work of art! Come by whenever "
		+ "you feel like you need a change!"
	),
	"skin": (
		"Here, take a look in the mirror. What do you think? Another satisfied customer, I presume. Come by "
		+ "whenever you want to change your skin!"
	),
	"color_lens": "The eye color has been changed as you selected.",
}
const ALREADY_TEXT: String = "You already have that %s, so the item was not used."
const ALREADY_NAMES: Dictionary[String, String] = {
	Beauty.HAIR: "hairstyle",
	Beauty.HAIR_COLOR: "hair color",
	Beauty.FACE: "face",
	Beauty.EYE_COLOR: "eye color",
	Beauty.SKIN: "skin color",
}
const NO_COUPON: String = (
	"Hmmm...it looks like you don't have our designated coupon...I'm afraid I can't do that without it. I'm "
	+ "sorry..."
)
const RANDOM_QUESTION: String = (
	"If you use a regular coupon your look will change RANDOMLY. Do you still want to use #b#t%d##k and change it up?"
)

## The coupons this NPC takes, in menu order.
var coupons: Array[int] = []
## The menu's greeting.
var greeting: String = ""


func talk() -> void:
	var coupon: int = coupons[0]
	if coupons.size() > 1:
		var text: String = greeting
		for index: int in coupons.size():
			text += "\r\n#L%d##i%d##t%d##l" % [index, coupons[index], coupons[index]]
		var choice: int = await ask_menu(todo(text))
		if choice < 0 or choice >= coupons.size():
			return
		coupon = coupons[choice]
	elif not greeting.is_empty() and await say(todo(greeting), false, true) != NEXT:
		return
	if count_item(coupon) <= 0:
		await say(todo(NO_COUPON))
		return
	var character: ServerCharacter = get_character()
	var kind: String = Beauty.get_kind(coupon)
	var choices: Array[int] = Beauty.get_choices(coupon, character.appearance, character.stats.gender)
	if choices.is_empty():
		await say(ALREADY_TEXT % ALREADY_NAMES[kind])
		return
	var picked: int
	if Beauty.is_random(coupon):
		if await ask_yes_no(todo(RANDOM_QUESTION % coupon)) != YES:
			return
		var roll: int = server.random.randi() if server != null else randi()
		picked = choices[roll % choices.size()]
	else:
		var item: ItemData = Assets.item(coupon)
		var coupon_name: String = "#b%s#k" % item.item_name if item != null else ""
		var text: String = ONE_CHOICE_TEXT % coupon_name if choices.size() == 1 else _choice_text(kind, coupon_name)
		var answer: Variant = await _ask(STYLE_CHOICE, text, { "coupon": coupon, "kind": kind, "styles": choices })
		if answer == null or not int(answer) in choices:
			return
		picked = int(answer)
	if not take_item(coupon):
		return
	var before: Array = character.get_look()
	ServerBeauty.set_appearance(session, Beauty.apply(character.appearance, kind, picked))
	await _ask(
		STYLE_RESULT,
		_result_text(kind, Beauty.is_random(coupon), picked),
		{ "before": before, "after": character.get_look() },
	)


static func _choice_text(kind: String, coupon_name: String) -> String:
	match kind:
		Beauty.HAIR, Beauty.HAIR_COLOR:
			return CHOICE_TEXTS[kind] % ["", coupon_name]
		Beauty.FACE, Beauty.EYE_COLOR:
			return CHOICE_TEXTS[kind] % coupon_name
	return CHOICE_TEXTS[kind]


static func _result_text(kind: String, random: bool, picked: int) -> String:
	match kind:
		Beauty.HAIR:
			return (
				RESULT_TEXTS["random_hair"] % Beauty.get_style_name(kind, picked)
				if random
				else RESULT_TEXTS["choice_hair"]
			)
		Beauty.HAIR_COLOR:
			return RESULT_TEXTS["random_haircolor" if random else "choice_haircolor"]
		Beauty.FACE:
			return RESULT_TEXTS["random_face" if random else "choice_face"]
		Beauty.EYE_COLOR:
			return RESULT_TEXTS["color_lens"]
	return RESULT_TEXTS["skin"]
