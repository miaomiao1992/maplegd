## PortalList (field/portal_list.gd): closed portals aren't found, and the journal portals name their quest; the
## house portals name their town (Housing.get_portal_town).
extends "res://test/fixtures/cw_test.gd"


func _portal(id: int, type: int, script_name: String = "", properties: Dictionary = { }) -> PortalData:
	var portal := PortalData.new()
	portal.id = id
	portal.portal_name = "p%d" % id
	portal.type = type
	portal.script_name = script_name
	portal.properties = properties
	return portal


func test_a_closed_portal_is_not_found() -> void:
	var list := PortalList.new([_portal(1, PortalList.Type.VISIBLE), _portal(2, PortalList.Type.TOUCH)])
	assert_not_null(list.find_key_portal(0, 0), "open")
	assert_not_null(list.find_touch_portal(0, 0), "open")
	list.closed = { 1: true, 2: true }
	assert_null(list.find_key_portal(0, 0), "closed: Up finds nothing")
	assert_null(list.find_touch_portal(0, 0), "closed: touching finds nothing")


func test_the_gate_of_a_portal() -> void:
	var journal: PortalData = _portal(1, PortalList.Type.SCRIPT_HIDDEN_ANIMATED, "pt_600009")
	assert_eq(PortalList.get_gate_quest(journal), 600009)
	assert_eq(PortalList.get_gate_quest(_portal(2, PortalList.Type.VISIBLE)), 0)
	var house: PortalData = _portal(3, PortalList.Type.VISIBLE, "", { "individual": { "housingTownID": 2 } })
	assert_eq(Housing.get_portal_town(house), Citizenship.KERNING)
	assert_eq(Housing.get_portal_town(journal), 0)
