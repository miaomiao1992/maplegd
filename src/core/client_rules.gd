@tool
## Chooses which client's behavior the clone follows wherever the clients differ. Classic World is the default
## and is preferred wherever its behavior is known (decomp/notes); v83, which the rest of the clone is built on
## and verified against, remains selectable for comparing against v83 recordings (debug/sync_replay.gd). A branch
## goes once a recording of the v83 client with Kaentake's Classic World rules ("gms-v83-cw",
## tools/sync_test/cw_rules.md) covers it and passes; the rules covered that way no longer branch.
class_name ClientRules
extends RefCounted

enum Client {
	CLASSIC_WORLD,
	V83,
}

## The client whose rules apply.
static var client: Client = Client.CLASSIC_WORLD
## True under Classic World's rules.
static var classic_world: bool:
	get:
		return client == Client.CLASSIC_WORLD
