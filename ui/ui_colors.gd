## Text colors many windows share (each also in the client's fType table, see [UiFontTypes]).
class_name UiColors
extends RefCounted

## The dark blue of window texts and titles (fType 283's color).
const TEXT_DARK := Color8(0x24, 0x47, 0x6B)
## Gray for offline names and an empty edit's hint.
const TEXT_DISABLED := Color8(0xA5, 0xA5, 0xA5)
## The orange of highlights, cooldowns and trigger keys (fType 11).
const HIGHLIGHT := Color8(0xFF, 0x99, 0x00)
## A room chat's own lines (fType 247).
const CHAT_OWN := Color8(0x21, 0x37, 0x54)
## A room chat's other speakers' lines (fType 249).
const CHAT_OTHER := Color8(0x00, 0x66, 0x99)
