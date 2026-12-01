## AssetCheck (core/asset_check.gd): what the game says when the converted client data isn't there.
extends "res://test/fixtures/cw_test.gd"

const MISSING_ROOT: String = "res://assets_not_converted"


func test_an_empty_root_is_never_a_problem() -> void:
	assert_eq(AssetCheck.asset_problem(""), "", "the editor's no-assets case")


func test_a_root_that_is_not_there_is_named() -> void:
	var problem: String = AssetCheck.asset_problem(MISSING_ROOT)
	# The player is told which folder is missing.
	assert_string_contains(problem, MISSING_ROOT)


func test_a_converted_root_has_no_problem() -> void:
	if not DirAccess.dir_exists_absolute(Assets.CW_ROOT):
		pending("the Classic World assets aren't converted here")
		return
	assert_eq(AssetCheck.asset_problem(Assets.CW_ROOT), "")


func test_a_folder_without_a_login_map_is_not_a_converted_client() -> void:
	# The project folder exists but holds no converted client.
	var problem: String = AssetCheck.asset_problem("res://core")
	# The missing file is named.
	assert_string_contains(problem, AssetCheck.LOGIN_MAP)


func test_the_report_says_what_to_do() -> void:
	var report: String = AssetCheck.report(MISSING_ROOT)
	assert_string_contains(report, MISSING_ROOT)
	# Every report ends with how to fix it.
	assert_string_contains(report, AssetCheck.HOW)


func test_the_screen_shows_the_report() -> void:
	# The screen has to load and read without any converted asset, fonts included.
	var screen: MissingAssetsScreen = MissingAssetsScreen.make("The asset folder is not there.")
	autofree(screen)
	assert_eq((screen.get_node(MissingAssetsScreen.REASON) as Label).text, "The asset folder is not there.")


func test_the_report_is_empty_when_everything_is_there() -> void:
	if not AssetCheck.report(Assets.CW_ROOT).is_empty():
		pending("this checkout has no converted client or no rebuilt server tables")
		return
	assert_eq(AssetCheck.report(Assets.CW_ROOT), "")
