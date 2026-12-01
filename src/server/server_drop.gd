## A drop on the ground of a field: an item or mesos, who may pick it up, and where it landed.
class_name ServerDrop
extends RefCounted

var id: int = 0
## The item, or 0 for mesos.
var item_id: int = 0
## An equip's own stats ([method EquipSlots.make_stats]); empty for other items.
var stats: Dictionary = { }
var count: int = 1
var meso: int = 0
## The character it belongs to, and who may pick it up ([constant DropPackets.OWN_OWNER] and so on).
var owner_id: int = 0
var own_type: int = DropPackets.OWN_OWNER
## Where it landed, and the mob it came from (its object id).
var x: int = 0
var y: int = 0
var source_id: int = 0
## When it can be picked up (after it lands), and when it disappears.
var ready_ms: int = 0
var expire_ms: int = 0
## Whether the item reactors were tested against it once it lay on the ground ([method ServerField.tick]).
var reactor_tested: bool = false
## Its Pick-Up Rights: the party's loot mode when it fell, the pick-up priority and the leader rule (drops.md
## 20a-20g).
var rights := DropRights.new()
## When the pick-up priority ends (server ms; while [member DropRights.priority_over] is false).
var priority_end_ms: int = 0
## Its mesos are split among the picker's party members on the map: the "All" method (social.md "Party" 8).
var split_mesos: bool = false
