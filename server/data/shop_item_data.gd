## One row of an NPC shop: the item, its price in mesos and the citizenship grade it needs (0 for none).
class_name ShopItemData
extends Resource

@export var item_id: int
@export var price: int
## Citizenship grade the row is locked behind (0: anyone). Citizenship isn't in the clone yet: rows with a grade
## stay hidden.
@export var citizen_grade: int
