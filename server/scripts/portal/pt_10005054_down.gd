## The way down at the bottom of Sleepy Dungeon V (CW script "pt_10005054_down", type 8, to map 999999999): live
## refuses everyone with the chat line "Something seems to be blocking you from entering." (the user's live
## screenshot, 2026-10-30; docs/dialogue/pt_10005054_down.md). What, if anything, opens it isn't known.
extends PortalScript


func enter() -> void:
	refuse("Something seems to be blocking you from entering.")
