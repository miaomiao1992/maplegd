## Base for every test: Classic World data and rules, and the shared fixtures.
## Extend it with: extends "res://test/fixtures/cw_test.gd"
extends GutTest

const ASSET_ROOT: String = "res://assets_cw"
const Snapshot: GDScript = preload("res://test/fixtures/snapshot.gd")
const ServerHarness: GDScript = preload("res://test/fixtures/server_harness.gd")


func before_all() -> void:
	Assets.root = ASSET_ROOT
	ClientRules.client = ClientRules.Client.CLASSIC_WORLD


## Pins [param value] to the snapshot file [param snapshot_name].
func assert_snapshot(snapshot_name: String, value: Variant) -> void:
	Snapshot.check(self, snapshot_name, value)
