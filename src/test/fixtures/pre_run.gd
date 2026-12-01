## GUT pre-run hook (.gutconfig.json "pre_run_script"): backs up the player's
## settings files before any test runs, then clears them, so every run starts
## from the default settings (a window the player left open, such as the stat
## window's Detail page, doesn't leak into the tests).
extends GutHookScript

const UserFilesGuard := preload("res://test/fixtures/user_files_guard.gd")


func run() -> void:
	UserFilesGuard.save()
	UserFilesGuard.clear()
