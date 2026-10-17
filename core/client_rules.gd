@tool
## Chooses between the 2003 alpha client's behaviour and v83's wherever the two differ. v83 is the default; the
## alpha rules exist to compare against the alpha client (tools/sync_test).
##
## Under the alpha rules:
## [br]- jumping without an arrow halves the horizontal speed, and air drag without input stays at full strength;
## [br]- a ladder jump keeps the climbing move action for its tick;
## [br]- a scrolling background's moving axis follows the screen (v83: it stays fixed to the map).
class_name ClientRules
extends RefCounted

## True to behave like the alpha client.
static var alpha: bool = false
