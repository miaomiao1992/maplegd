## The admin dev tools' server side (the F8 window, [DevToolsClient]): who is an admin, and every dev request,
## refused for anyone else. Admins: an account with the GM flag (account data "gm", set by /setgm), an account named
## in server_rules.cfg ([member ServerRules.admin_accounts]), and the in-process server's direct join (the offline
## debug scene; no account). The switches live on the character ([member ServerCharacter.dev]).
class_name ServerDevTools
extends RefCounted


## Whether [param session] may use the dev tools.
static func is_admin(session: ClientSession) -> bool:
	if session == null or session.character == null:
		return false
	if bool(session.account_data.get("gm", false)):
		return true
	if not session.account_name.is_empty() and session.account_name.to_lower() in ServerRules.admin_accounts:
		return true
	return session.local and session.account_id == 0


## Tells [param session] whether it is an admin and its current switches (on field entry and after a change).
static func send_state(session: ClientSession) -> void:
	var admin: bool = is_admin(session)
	session.send_to_client(Packet.dev_state(admin, session.character.dev.to_dictionary() if admin else {}))


## A dev request ([constant Packet.DEV]) from [param session]; dropped unless it is an admin.
static func handle(_server: GameServer, session: ClientSession, message: Dictionary) -> void:
	if not is_admin(session):
		return
	match str(message.get("action", "")):
		Packet.DEV_SETTINGS:
			session.character.dev.apply(message.get("settings", {}))
			send_state(session)
