## GUT post-run hook (.gutconfig.json "post_run_script"): puts the player's
## settings files back as they were before the run.
extends GutHookScript

const UserFilesGuard := preload("res://test/fixtures/user_files_guard.gd")


func run() -> void:
	UserFilesGuard.restore()
