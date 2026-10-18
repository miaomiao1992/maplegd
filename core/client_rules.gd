@tool
## Chooses which client's behaviour the clone follows wherever the clients differ. Classic World is the default
## and is preferred wherever its behaviour is known (decomp/notes); v83 and the 2003 alpha remain for comparing
## against those clients' recordings (debug/sync_replay.gd, tools/sync_test).
##
## Under the alpha rules:
## [br]- jumping without an arrow halves the horizontal speed, and air drag without input stays at full strength;
## [br]- a ladder jump keeps the climbing move action for its tick;
## [br]- a scrolling background's moving axis follows the screen (v83: it stays fixed to the map).
## [br]Under the Classic World rules (where v83 differs):
## [br]- a mob waits its attack's or skill's afterDelay before it starts another, and each attack keeps its own
## cooltime;
## [br]- projectiles aim no steeper than their slope cap for any shallower aim (v83 only caps at 45 degrees and
## beyond);
## [br]- a mob attack lands while the hit timer is at or below zero (a miss doesn't protect), once per attack
## count.
class_name ClientRules
extends RefCounted

enum Client {
	CLASSIC_WORLD,
	V83,
	ALPHA,
}

## The client whose rules apply.
static var client: Client = Client.CLASSIC_WORLD
## True under the alpha client's rules.
static var alpha: bool:
	get:
		return client == Client.ALPHA
## True under Classic World's rules.
static var classic_world: bool:
	get:
		return client == Client.CLASSIC_WORLD
