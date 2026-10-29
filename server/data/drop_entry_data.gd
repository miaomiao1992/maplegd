## One item a mob template can drop: its chance and quantity, and where the row comes from. Classic World's
## tables are unpublished, so every row keeps its sources (docs/roadmap/data/drops/README.md) and a later CW
## observation can override it.
class_name DropEntryData
extends Resource

## The item (a Classic World id), its chance per kill (0..1; 0 when no source gives a rate, so it never drops)
## and how many drop at once. The chance takes steps of one in ten million: a plain float field rounds what is typed
## in the inspector to 0.001, so rarer rates became 0 (the user, 2026-10-29).
@export var item_id: int = 0
@export_range(0.0, 1.0, 0.0000001) var chance: float = 0.0
@export var min_count: int = 1
@export var max_count: int = 1
## Sources: the rate is OSMLib's (old GMS) for [member gms_item], mapped to CW by [member item_map]
## ("meowdb-pair", "name", "name-multi" …); NiaMeowDB's OSMLib section shows the item; pre-Big Bang MSEA's
## reference list has it; CW players' up / down votes for it.
@export var from_osmlib: bool = false
@export var gms_item: int = 0
@export var item_map: String = ""
@export var shown_in_meowdb_osmlib: bool = false
@export var in_msea_reference: bool = false
@export var community_up: float = 0.0
@export var community_down: float = 0.0
## Set when the row was checked against Classic World itself (overrides the sources above).
@export var observed: bool = false


## Whether players or the MSEA reference list confirm the item drops in Classic World.
func is_confirmed() -> bool:
	return observed or in_msea_reference or community_up > community_down
