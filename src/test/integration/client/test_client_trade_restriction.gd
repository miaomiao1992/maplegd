## The account's trade restriction on the client (field/trade_client.gd, ui/item_window.gd; items.md "Dropping an
## item on the field", v2.0.0): the server's "restricted until" time refuses drops (but the excepted items) and
## trades with the "has been extended" notice.
extends "res://test/fixtures/cw_test.gd"

const PeopleFixture := preload("res://test/integration/client/people_helpers.gd")
const NOTICE_START: String = "The trade restriction period for your account has been extended."
const SNAIL_SHELL: int = 4000000
## An account id for the client's session: a local session without one is an admin, never restricted.
const ACCOUNT: int = 7

var client: PeopleFixture


func before_each() -> void:
	client = PeopleFixture.new(self)


func after_each() -> void:
	client.free_field()


## Restricts the client's account for another hour and tells its client, as the first stage would.
func _restrict() -> void:
	var own: ClientSession = client.own_session()
	own.account_id = ACCOUNT
	own.account_data[TradeRestriction.ACCOUNT_KEY] = int(GameServer.get_unix_time()) + 3600
	ServerTrades.send_restriction(own)
	client.step(2)


func test_no_restriction_by_default() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	assert_eq(client.field.trade_client.restricted_until, TradeRestriction.NONE)
	assert_eq(client.field.hud.item_window.get_drop_refusal.call(SNAIL_SHELL), "")


func test_a_restricted_account_drops_only_the_excepted_items() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	_restrict()
	var window: ItemWindow = client.field.hud.item_window
	var refusal: String = window.get_drop_refusal.call(SNAIL_SHELL)
	assert_true(refusal.begins_with(NOTICE_START), refusal)
	assert_true(refusal.contains("Time remaining: 00:59:5") or refusal.contains("Time remaining: 01:00:00"), refusal)
	for item_id: int in TradeRestriction.DROP_EXCEPTIONS:
		assert_eq(window.get_drop_refusal.call(item_id), "", "item %d still drops" % item_id)


func test_a_restricted_accounts_trade_request_shows_the_notice() -> void:
	await client.start("Hero", ServerHarness.HENESYS)
	var bob: ClientSession = client.join_other("Bob", ServerHarness.HENESYS)
	client.step(3)
	_restrict()
	ServerHarness.take(bob)
	var lines: int = client.log_lines().size()
	# Past the 500 ms between exclusive requests.
	client.field.hud.exclusive_gate.clear()
	client.field.hud.exclusive_gate._last_ms = -ExclusiveGate.DEFAULT_GAP_MS
	client.sent.clear()
	client.field.trade_client.request(bob.character.id)
	assert_eq(client.sent_with_op(Packet.TRADE).size(), 1, "the request goes out")
	client.step(3)
	assert_true(client.field.hud.is_modal_open(), "the restriction notice shows")
	assert_eq(client.hud_nodes(NoticeDialog).size(), 1)
	assert_eq(client.hud_nodes(TradeWindow).size(), 0, "no trade window")
	assert_eq(client.log_lines_since(lines), [] as Array[Array], "no chat line for it")
	assert_eq(
		ServerHarness.with_op(ServerHarness.take(bob), Packet.TRADE_EVENT),
		[] as Array[Dictionary],
		"nobody is invited",
	)
