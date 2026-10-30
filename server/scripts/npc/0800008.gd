## Fredrick, the Store Banker at the Free Market Entrance (CW script "npc_800008"): talking to him opens the Mailbox
## (the user, live 2026-10-30), where a closed shop's leftovers arrive ([ServerPlayerShops]).
extends NpcScript


func talk() -> void:
	ServerMail.open(session)
