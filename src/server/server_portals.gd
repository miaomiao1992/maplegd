## The server's half of portals (decomp/spec/field.md "Portals and map transfer"): a transfer request names a portal
## of the character's map, which the server checks before sending the character on (SET_FIELD) or refusing
## (TRANSFER_IGNORED). A script portal request runs the portal's script ([PortalScript],
## res://server/scripts/portal/<script>.gd). In-map teleports never reach the server's checks: the client moves
## the character itself.
class_name ServerPortals
extends RefCounted

const SCRIPT_PATH: String = "res://server/scripts/portal/%s.gd"
## How far from a portal (each axis) the reported position may be: the Up key's box (±20, ±50) and the touch box
## (±50) plus slack for movement still in flight. The server's own choice; CW's check is server-side.
const REACH_X: int = 100
const REACH_Y: int = 100


## A transfer request through portal [code]portal_name[/code], the character at [code]x, y[/code].
static func transfer(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var portal: PortalData = _find_usable(session, message)
	if portal == null or portal.type in PortalList.SCRIPT_TYPES:
		GameServer.unlock(session)
		return
	if (
		portal.target_map == PortalList.NO_MAP
		or (
			portal.target_map == Assets.get_map_template(session.field.map_id)
			and portal.type not in PortalList.NO_LOCAL_TELEPORT_TYPES
		)
	):
		# In-map teleports are the client's; nothing to do but unlock. Changeable portals (pt 4 / 5) always
		# transfer, even to their own map. An instanced map's portals name its template (Pig Town 80003200's
		# pt00-pt02), so they stay in-map in every copy.
		GameServer.unlock(session)
		return
	var town: int = Housing.get_portal_town(portal)
	if town != 0:
		_enter_house(server, session, town)
		return
	if not Assets.has_map(portal.target_map):
		session.send_to_client(TransferPackets.transfer_ignored(TransferPackets.CLOSED))
		return
	server.set_field(session, portal.target_map, portal.target_portal_name)


## A house portal ([method Housing.get_portal_town]): into the account's own house in [param town]; nothing without
## one there (the client doesn't show the portal then).
static func _enter_house(server: GameServer, session: ClientSession, town: int) -> void:
	var housing: ServerHousing = server.get_housing()
	var owner: int = ServerHousing.get_owner_key(session)
	# Unlocked first, like the Return Scroll to My Home: a refused visit answers with its result.
	GameServer.unlock(session)
	if int(housing.get_house(owner).get("town", 0)) == town:
		housing.visit(server, session, owner, "")


## A script portal request: runs the script of portal [code]portal_name[/code]. The client is unlocked afterwards
## unless the script sent the character elsewhere.
static func run_script(server: GameServer, session: ClientSession, message: Dictionary) -> void:
	var portal: PortalData = _find_usable(session, message)
	if portal == null or portal.script_name.is_empty() or portal.type not in PortalList.SCRIPT_TYPES:
		GameServer.unlock(session)
		return
	var path: String = SCRIPT_PATH % portal.script_name
	var script: PortalScript = (load(path) as GDScript).new() as PortalScript if ResourceLoader.exists(path) else null
	if script == null:
		# A live portal without a script yet says so (searchable), like the stand-ins' todo().
		session.send_to_client(
			TransferPackets.transfer_ignored(TransferPackets.TEXT, "[TODO_PORTAL] %s" % portal.script_name)
		)
		return
	script.session = session
	script.server = server
	script.portal = portal
	script.enter()
	if not script.answered:
		GameServer.unlock(session)


## The portal named in [param message] when the character is alive, in a field and near it; else null.
static func _find_usable(session: ClientSession, message: Dictionary) -> PortalData:
	if session.field == null or session.character.stats.hp <= 0:
		return null
	var portal: PortalData = session.field.data.find_portal(str(message.get("portal_name", "")))
	if portal == null or portal.type == PortalList.Type.SPAWN:
		return null
	if absi(int(message.get("x", 0)) - portal.x) > REACH_X or absi(int(message.get("y", 0)) - portal.y) > REACH_Y:
		return null
	return portal
