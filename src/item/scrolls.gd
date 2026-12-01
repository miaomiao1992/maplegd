## Scrolls' shared rules and wire codes (decomp/spec/items.md "Scrolling", "Scroll outcome"): which items are
## scrolls and the results the server sends with [method InventoryPackets.scroll_result]. The scrolling itself is the
## server's ([ServerScrolls]).
class_name Scrolls
extends RefCounted

enum Result {
	FAILED,
	SUCCEEDED,
	DESTROYED,
	CANNOT_USE,
}

## Scrolls are Use items 204xxxx.
const SCROLL_PREFIX: int = 204
