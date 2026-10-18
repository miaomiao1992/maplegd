@tool
## Chooses which client's behaviour the clone follows wherever the clients differ. Classic World is the default
## and is preferred wherever its behaviour is known (decomp/notes); v83, which the rest of the clone is built on
## and verified against, remains selectable for comparing against v83 recordings (debug/sync_replay.gd). Its
## branches can go once Classic World behaviour can be checked against recordings of its own.
##
## Under the Classic World rules (where v83 differs):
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
}

## The client whose rules apply.
static var client: Client = Client.CLASSIC_WORLD
## True under Classic World's rules.
static var classic_world: bool:
	get:
		return client == Client.CLASSIC_WORLD
