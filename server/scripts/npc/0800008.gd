## Fredrick, the Store Banker at the Free Market Entrance (CW script "npc_800008"). The clone mails a closed shop's
## leftovers from him ([ServerPlayerShops]), so his stand-in line says so (M). Tagged TODO_DIALOG.
extends NpcScript


func talk() -> void:
	await say(
		todo(
			"I'm #p%d#, the store banker. The items and mesos your shop leaves behind are sent to you by " % npc_id
			+ "mail."
		)
	)
