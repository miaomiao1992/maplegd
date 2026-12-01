## The Cash Shop's messages ([ServerCashShop]); the actions are in [CashShopRules].
## The ops stay in [Packet], the op registry.
class_name CashShopPackets
extends PacketBuilder


static func cash_shop(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.CASH_SHOP, action, extra)


static func cash_shop_event(action: int, extra: Dictionary = { }) -> Dictionary:
	return _with_action(Packet.CASH_SHOP_EVENT, action, extra)
