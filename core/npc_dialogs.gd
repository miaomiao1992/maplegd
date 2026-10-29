## The NPC script dialogs' wire values (decomp/spec/npcs.md "Script dialogs"): the dialog types (CW numbering), the
## citizenship contract's result, the salon's style dialogs, and the answers. The scripts run on the server
## ([NpcScript]); the client only shows the dialogs.
class_name NpcDialogs
extends RefCounted

## Dialog types (CW numbering; npcs.md 3).
const SAY: int = 1
const YES_NO: int = 3
const ASK_TEXT: int = 4
const ASK_NUMBER: int = 5
const ASK_MENU: int = 6
const ACCEPT: int = 16
## The citizenship contract's result (its kinds are 67-71).
const CONTRACT_RESULT: int = 72
## The salon's style choice (the avatar dialog, CUtilDlgEx kind 18; "coupon", "kind", "styles"): the chosen style's
## full id, or null; and the result (UtilDlgEx_AvatarResult; "before", "after" looks): confirmed (1) or null.
const STYLE_CHOICE: int = 18
const STYLE_RESULT: int = 73
## Param bit 0x10: the player speaks, on the left (selfStart quests' lines and the head bulb's menu; RE 2026-10-28,
## npcs.md 6-7).
const PARAM_PLAYER_LEFT: int = 0x10
## Param bits 0x02 / 0x04: the player / the NPC speaks on the right, in the flipped layout (npcs.md 6; the event
## scripts' dialogs live: Jay, Mong from Kong and the Adventurer's Journal, 2026-10-29).
const PARAM_PLAYER_RIGHT: int = 0x02
const PARAM_NPC_RIGHT: int = 0x04
## Any of the bits that put the speaker on the right.
const PARAM_SPEAKER_RIGHT: int = PARAM_PLAYER_RIGHT | PARAM_NPC_RIGHT
## Answers: Say 1 next / 0 prev, YesNo and Accept 1 / 0, everything −1 when closed.
const NEXT: int = 1
const PREV: int = 0
const YES: int = 1
const NO: int = 0
const CLOSED: int = -1
