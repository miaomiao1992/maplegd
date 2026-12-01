## What each script item does (decomp/spec/items.md "Special consumables" 5). The client holds no contents: these
## are the clone's server rules, taken from each item's description and the RE's outfit-set table, and chosen (M)
## where the description lists nothing. Entries are [item id, count, days (0 = permanent)].
## Kinds:
## - "give": the "items" all at once (all or nothing).
## - "choose": "pick" of the "options" by menu, each at most once; with "items" given too.
## - "points": "amount" Maple Points (CW's Leaf Points, renamed in the clone).
## - "storage": 5 more storage slots, up to 150. "slots": 5 more slots in a chosen tab (Equip, Use, Set-up, Etc).
## - "random": one of the "pool" entries ("pool_female" for a female character, when present); an entry may carry a
##   fourth value, its weight (1 when left out).
## - "read": shows "text" and keeps the item.
## - "journal": an Adventurer's Journal page: reading it starts "quest" (the next mark) when it can start, and shows
##   that quest's in-progress line; the page is kept (M: CW's "consume_24300xx" scripts are server-side).
## Every kind but "read" uses the item up. "npc" is the dialog's speaker when the item's own is missing.
class_name ScriptItemTable
extends RefCounted

const DEFAULT_NPC: int = 9010000
const FEST_HATS: Array[Array] = [[1007081, 1, 0], [1007082, 1, 0], [1007084, 1, 0]]
const FEST_GIFTS: Array[Array] = [[5000011, 1, 30], [3015000, 1, 0], [2430012, 1, 0], [2430013, 1, 0]]
const FOUNDER_SNAIL: Array[Array] = [[1007126, 1, 0], [5010006, 1, 0], [2210007, 50, 90], [2430023, 1, 30]]
const FOUNDER_MUSHROOM: Array[Array] = [[1007127, 1, 0], [5010007, 1, 0], [2430024, 1, 30]]
const FOUNDER_ZAKUM: Array[Array] = [
	[1007128, 1, 0],
	[5010008, 1, 0],
	[2430026, 1, 30],
	[2430027, 1, 30],
	[2430025, 1, 30],
]
const JEWEL_ORES: Array[Array] = [
	[4020000, 1, 0],
	[4020001, 1, 0],
	[4020002, 1, 0],
	[4020003, 1, 0],
	[4020004, 1, 0],
	[4020005, 1, 0],
	[4020006, 1, 0],
	[4020007, 1, 0],
	[4020008, 1, 0],
]
## The weight of a Black Sack in the Companion's Magic Box (M: the other rewards weigh 5).
const KPQ_BOX_SACK: int = 1
const KPQ_BOX_OTHER: int = 5
const KPQ_BOX: Array[Array] = [
	[4020008, 1, 0, KPQ_BOX_OTHER],
	[4003000, 10, 0, KPQ_BOX_OTHER],
	[4010001, 8, 0, KPQ_BOX_OTHER],
	[4020000, 8, 0, KPQ_BOX_OTHER],
	[4010006, 5, 0, KPQ_BOX_OTHER],
	[4020002, 8, 0, KPQ_BOX_OTHER],
	[4020006, 8, 0, KPQ_BOX_OTHER],
	[4010003, 8, 0, KPQ_BOX_OTHER],
	[4010000, 8, 0, KPQ_BOX_OTHER],
	[4020005, 8, 0, KPQ_BOX_OTHER],
	[4010002, 8, 0, KPQ_BOX_OTHER],
	[4020007, 1, 0, KPQ_BOX_OTHER],
	[4010005, 8, 0, KPQ_BOX_OTHER],
	[4010004, 8, 0, KPQ_BOX_OTHER],
	[4020003, 8, 0, KPQ_BOX_OTHER],
	[4020004, 8, 0, KPQ_BOX_OTHER],
	[4020001, 8, 0, KPQ_BOX_OTHER],
	[2000000, 5, 0, KPQ_BOX_OTHER],
	[2022000, 10, 0, KPQ_BOX_OTHER],
	[2022003, 10, 0, KPQ_BOX_OTHER],
	[2000004, 5, 0, KPQ_BOX_OTHER],
	[2000002, 15, 0, KPQ_BOX_OTHER],
	[2000003, 10, 0, KPQ_BOX_OTHER],
	[2000001, 15, 0, KPQ_BOX_OTHER],
	[2000008, 15, 0, KPQ_BOX_OTHER],
	[2002004, 5, 0, KPQ_BOX_OTHER],
	[2040514, 1, 0, KPQ_BOX_OTHER],
	[2040518, 1, 0, KPQ_BOX_OTHER],
	[2040510, 1, 0, KPQ_BOX_OTHER],
	[2040502, 1, 0, KPQ_BOX_OTHER],
	[2040506, 1, 0, KPQ_BOX_OTHER],
	[2040002, 1, 0, KPQ_BOX_OTHER],
	[2040602, 1, 0, KPQ_BOX_OTHER],
	[2040706, 1, 0, KPQ_BOX_OTHER],
	[2040402, 1, 0, KPQ_BOX_OTHER],
	[2040305, 1, 0, KPQ_BOX_OTHER],
	[2040301, 1, 0, KPQ_BOX_OTHER],
	[2040309, 1, 0, KPQ_BOX_OTHER],
	[2040313, 1, 0, KPQ_BOX_OTHER],
	[2041014, 1, 0, KPQ_BOX_OTHER],
	[1032007, 1, 0, KPQ_BOX_OTHER],
	[1002081, 1, 0, KPQ_BOX_OTHER],
	[1032009, 1, 0, KPQ_BOX_OTHER],
	[1032004, 1, 0, KPQ_BOX_OTHER],
	[1002082, 1, 0, KPQ_BOX_OTHER],
	[1032005, 1, 0, KPQ_BOX_OTHER],
	[1032008, 1, 0, KPQ_BOX_OTHER],
	[1002083, 1, 0, KPQ_BOX_OTHER],
	[1032003, 1, 0, KPQ_BOX_OTHER],
	[3000054, 1, 0, KPQ_BOX_OTHER],
	[2100010, 1, 0, KPQ_BOX_SACK],
	[2100011, 1, 0, KPQ_BOX_SACK],
	[2100000, 1, 0, KPQ_BOX_SACK],
]
## The journal pages' readable text is a server script CW keeps; the clone shows each quest's hint (TODO_DIALOG).
const JOURNAL_TEXT: String = "The ink has faded, but a few lines can still be read. Perhaps Jay in Henesys knows more."
## The Thief's Note's text isn't known either (TODO_DIALOG).
const NOTE_TEXT: String = "The writing on the note is too smudged to read."

const ITEMS: Dictionary[int, Dictionary] = {
	# Companion's Magic Box, the Kerning party quest's reward (NPC 800001 Cloto): one of NiaMeowDB's community list
	# (item-db 217, 2026-11-27; entries voted down more than up left out, the "(Alt)" Blue Potion read as the
	# account-sharable one). The amounts are the list's; the odds aren't known (M: even, the Black Sacks a fifth of
	# that since CW v2.1.0's "decreased chance").
	2430000: { "kind": "random", "npc": 800001, "pool": KPQ_BOX },
	# Nyroth's Mystery Deco Box (CW v2.0.0; sold by Nyroth in the Cave Fairy Sanctuary): one of the eight Forgotten
	# Hollow furniture items its description lists (M: even odds).
	2430001: {
		"kind": "random",
		"pool": [
			[3000072, 1, 0],
			[3000073, 1, 0],
			[3000074, 1, 0],
			[3000075, 1, 0],
			[3000076, 1, 0],
			[3000077, 1, 0],
			[3000078, 1, 0],
			[3000079, 1, 0],
		],
	},
	# Zelya's Magic Box (CW v2.0.0), with the Magic Box's description and icon: M, the same jewel ores.
	2430002: { "kind": "random", "pool": JEWEL_ORES },
	# The Hired Merchants Box isn't given: hired merchants aren't live in CW.
	2430003: {
		"kind": "give",
		"items": [
			[2430005, 1, 0],
			[5140000, 1, 0],
			[5070000, 10, 0],
			[5070001, 5, 0],
			[2000000, 30, 0],
			[2000003, 30, 0],
			[5130000, 3, 0],
		],
	},
	2430004: { "kind": "points", "amount": 1000 },
	2430005: { "kind": "points", "amount": 5000 },
	2430006: { "kind": "points", "amount": 10000 },
	2430007: { "kind": "points", "amount": 50000 },
	2430008: { "kind": "points", "amount": 100000 },
	2430009: { "kind": "give", "items": FEST_GIFTS + [[5150000, 1, 0], [5152000, 1, 0], [2430014, 1, 0]] },
	2430010: { "kind": "give", "items": FEST_GIFTS + [[5150000, 2, 0], [5152000, 2, 0], [2430015, 1, 0]] },
	2430011: { "kind": "give", "items": FEST_GIFTS + [[5150000, 3, 0], [5152000, 3, 0], [2430016, 1, 0]] },
	2430012: { "kind": "give", "items": [[1112109, 1, 0]] },
	2430013: { "kind": "give", "items": [[1112220, 1, 0]] },
	2430014: { "kind": "choose", "pick": 1, "options": FEST_HATS },
	2430015: { "kind": "choose", "pick": 2, "options": FEST_HATS },
	2430016: { "kind": "give", "items": FEST_HATS },
	2430017: { "kind": "give", "items": FOUNDER_SNAIL },
	2430018: {
		"kind": "give",
		"items": FOUNDER_MUSHROOM + [[1007126, 1, 0], [5010006, 1, 0], [2210007, 1, 90], [2430023, 1, 30]],
	},
	2430019: {
		"kind": "give",
		"items": FOUNDER_ZAKUM + FOUNDER_MUSHROOM
		+ [[1007126, 1, 0], [5010006, 1, 0], [2210007, 1, 90], [2430023, 1, 30]],
	},
	2430020: { "kind": "give", "items": FOUNDER_MUSHROOM },
	2430021: { "kind": "give", "items": FOUNDER_ZAKUM },
	2430022: { "kind": "give", "items": FOUNDER_ZAKUM + FOUNDER_MUSHROOM },
	2430023: {
		"kind": "give",
		"items": [[1007129, 1, 0], [1057073, 1, 0], [1107009, 1, 0], [1077041, 1, 0], [1087012, 1, 0], [1702027, 1, 0]],
	},
	2430024: {
		"kind": "give",
		"items": [[1007130, 1, 0], [1057074, 1, 0], [1077042, 1, 0], [1087013, 1, 0], [1702028, 1, 0], [1017020, 1, 0]],
	},
	2430025: {
		"kind": "give",
		"items": [[1007131, 1, 0], [1057075, 1, 0], [1107010, 1, 0], [1077043, 1, 0], [1702029, 1, 0]],
	},
	2430026: { "kind": "give", "items": [[1112110, 1, 0]] },
	2430027: { "kind": "give", "items": [[1112221, 1, 0]] },
	# The outfit sets (the RE's table; a set gives its selector coupon where the overall has a Winter version).
	2430028: {
		"kind": "give",
		"items": [[2430029, 1, 0], [1077044, 1, 0], [1702030, 1, 0], [1037001, 1, 0], [2542000, 1, 0], [2897000, 1, 0]],
	},
	2430029: { "kind": "choose", "pick": 1, "options": [[1057076, 1, 0], [1057077, 1, 0]] },
	2430030: {
		"kind": "give",
		"items": [[2430029, 1, 0], [1077044, 1, 0], [1702030, 1, 0], [1037001, 1, 0], [2542001, 1, 0], [2897000, 1, 0]],
	},
	2430031: {
		"kind": "give",
		"items": [[1057078, 1, 0], [1077044, 1, 0], [1702030, 1, 0], [1037001, 1, 0], [2542002, 1, 0], [2897000, 1, 0]],
	},
	2430032: {
		"kind": "give",
		"items": [[2430033, 1, 0], [1077045, 1, 0], [1702031, 1, 0], [2542003, 1, 0], [2897001, 1, 0]],
	},
	2430033: { "kind": "choose", "pick": 1, "options": [[1057079, 1, 0], [1057080, 1, 0]] },
	2430034: {
		"kind": "give",
		"items": [[2430035, 1, 0], [2430036, 1, 0], [2430037, 1, 0], [1702032, 1, 0], [2542004, 1, 0], [2897002, 1, 0]],
	},
	2430035: { "kind": "choose", "pick": 1, "options": [[1057081, 1, 0], [1057082, 1, 0]] },
	2430036: { "kind": "choose", "pick": 1, "options": [[1077046, 1, 0], [1077047, 1, 0]] },
	2430037: { "kind": "choose", "pick": 1, "options": [[1087014, 1, 0], [1087015, 1, 0]] },
	2430038: {
		"kind": "give",
		"items": [[1057083, 1, 0], [1077048, 1, 0], [1702033, 1, 0], [2542005, 1, 0], [2897003, 1, 0]],
	},
	2430039: {
		"kind": "give",
		"items": [[1057084, 1, 0], [1077049, 1, 0], [1702034, 1, 0], [1087016, 1, 0], [2542006, 1, 0], [2897004, 1, 0]],
	},
	2430040: {
		"kind": "give",
		"items": [[1057085, 1, 0], [1077050, 1, 0], [1702035, 1, 0], [1087017, 1, 0], [1007123, 1, 0], [2897005, 1, 0]],
	},
	2430041: { "kind": "give", "items": [[1057086, 1, 0], [1077051, 1, 0], [1007124, 1, 0], [2897006, 1, 0]] },
	2430042: { "kind": "give", "items": [[1057087, 1, 0], [1077052, 1, 0], [1007125, 1, 0], [2897007, 1, 0]] },
	# M: one of the 10 normal weather items, as an item.
	2430043: {
		"kind": "random",
		"pool": [
			[5120000, 1, 0],
			[5120001, 1, 0],
			[5120002, 1, 0],
			[5120003, 1, 0],
			[5120004, 1, 0],
			[5120005, 1, 0],
			[5120006, 1, 0],
			[5120007, 1, 0],
			[5120008, 1, 0],
			[5120009, 1, 0],
		],
	},
	2430047: { "kind": "journal", "quest": 600005 },
	2430048: { "kind": "journal", "quest": 600006 },
	2430049: { "kind": "journal", "quest": 600007 },
	2430050: { "kind": "journal", "quest": 600008 },
	2430051: { "kind": "journal", "quest": 600009 },
	2430052: { "kind": "journal", "quest": 600010 },
	# M: "various gifts".
	2430053: { "kind": "give", "items": [[2000000, 30, 0], [2000003, 30, 0], [5130000, 1, 0]] },
	2430054: { "kind": "give", "items": [[2000000, 30, 0], [2000003, 30, 0], [5130000, 1, 0]] },
	2430055: { "kind": "give", "items": [[2000000, 30, 0], [2000003, 30, 0], [5130000, 1, 0]] },
	2430056: { "kind": "give", "items": [[2000000, 30, 0], [2000003, 30, 0], [5130000, 1, 0]] },
	2430057: { "kind": "give", "items": [[2000000, 30, 0], [2000003, 30, 0], [5130000, 1, 0]] },
	2430058: { "kind": "give", "items": [[2000000, 30, 0], [2000003, 30, 0], [5070000, 3, 0]] },
	2430059: { "kind": "read", "text": NOTE_TEXT },
	2430060: { "kind": "give", "items": [[2010008, 20, 30], [5070000, 3, 30], [5140000, 1, 30]] },
	2430061: { "kind": "give", "items": [[2450000, 6, 0], [2030000, 5, 0], [2430043, 5, 0], [2430062, 1, 0]] },
	# M: one avatar overall, 10 days (the description: untradable, 10 days).
	2430062: { "kind": "choose", "pick": 1, "options": [[1057073, 1, 10], [1057074, 1, 10], [1057075, 1, 10]] },
	2430063: { "kind": "give", "items": [[1112111, 1, 30]] },
	2430064: { "kind": "give", "items": [[1112224, 1, 30]] },
	5680000: { "kind": "storage" },
	5680001: { "kind": "slots" },
	5680002: {
		"kind": "give",
		"items": [[2430029, 1, 0], [1077044, 1, 0], [1702030, 1, 0], [1037001, 1, 0], [2542000, 1, 0], [2897000, 1, 0]],
	},
	5680003: {
		"kind": "give",
		"items": [[2430029, 1, 0], [1077044, 1, 0], [1702030, 1, 0], [1037001, 1, 0], [2542001, 1, 0], [2897000, 1, 0]],
	},
	5680004: {
		"kind": "give",
		"items": [[1057078, 1, 0], [1077044, 1, 0], [1702030, 1, 0], [1037001, 1, 0], [2542002, 1, 0], [2897000, 1, 0]],
	},
	5680005: {
		"kind": "give",
		"items": [[2430033, 1, 0], [1077045, 1, 0], [1702031, 1, 0], [2542003, 1, 0], [2897001, 1, 0]],
	},
	5680006: {
		"kind": "give",
		"items": [[2430035, 1, 0], [2430036, 1, 0], [2430037, 1, 0], [1702032, 1, 0], [2542004, 1, 0], [2897002, 1, 0]],
	},
	5680007: {
		"kind": "give",
		"items": [[1057083, 1, 0], [1077048, 1, 0], [1702033, 1, 0], [2542005, 1, 0], [2897003, 1, 0]],
	},
	5680008: {
		"kind": "give",
		"items": [[1057084, 1, 0], [1077049, 1, 0], [1702034, 1, 0], [1087016, 1, 0], [2542006, 1, 0], [2897004, 1, 0]],
	},
	5680009: {
		"kind": "give",
		"items": [[1057085, 1, 0], [1077050, 1, 0], [1702035, 1, 0], [1087017, 1, 0], [1007123, 1, 0], [2897005, 1, 0]],
	},
	5680010: { "kind": "give", "items": [[1057086, 1, 0], [1077051, 1, 0], [1007124, 1, 0], [2897006, 1, 0]] },
	5680011: { "kind": "give", "items": [[1057087, 1, 0], [1077052, 1, 0], [1007125, 1, 0], [2897007, 1, 0]] },
	5680012: { "kind": "give", "items": [[5130000, 10, 0]] },
	5680013: { "kind": "give", "items": [[5070001, 10, 0]] },
	5680014: { "kind": "give", "items": [[5249000, 30, 0]] },
	5680015: { "kind": "give", "items": [[5070016, 5, 0]] },
	5680016: { "kind": "give", "items": [[5070000, 20, 0]] },
	# M: its description lists nothing.
	5680017: { "kind": "give", "items": [[5130000, 1, 0]] },
}
