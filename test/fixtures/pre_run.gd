## GUT pre-run hook (.gutconfig.json "pre_run_script"): backs up the player's
## settings files before any test runs.
extends GutHookScript

const UserFilesGuard := preload("res://test/fixtures/user_files_guard.gd")


func run() -> void:
	UserFilesGuard.save()
