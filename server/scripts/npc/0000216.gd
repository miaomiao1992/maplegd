## Brittany, Henesys Hair Salon (CW script; v40b 1012104): [BeautySalonScript] with 5150000, 5151000.
extends BeautySalonScript


func _init() -> void:
	coupons = [5150000, 5151000]
	greeting = (
		"I'm Brittany the assistant. If you have a coupon by any chance, then how about letting me change "
		+ "your hairdo?"
	)
