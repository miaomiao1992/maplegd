## A chat line's log type, as the server sends it with a chat line and the chat log keeps it
## (decomp/notes/research_passes/social_chat.md "Types in use"); the colors each type is drawn with live in
## [ChatLog].
class_name ChatType
extends RefCounted

const NORMAL: int = 0
## Gray lines (type 6), e.g. the EXP lost on death.
const GRAY: int = 6
const WHISPER: int = 1
const PARTY: int = 2
const BUDDY: int = 3
## Yellow lines, e.g. the login welcome (type 7's color; which type live sends it with is M).
const YELLOW: int = 7
const NOTICE: int = 9
const ADMIN: int = 10
const SYSTEM: int = 11
const MEGAPHONE: int = 12
const SUPER_MEGAPHONE: int = 13
const ITEM_MEGAPHONE: int = 15
const DOUBLE_ITEM_MEGAPHONE: int = 37
## A weather item's message ("Name : text"; field.md "Weather" 2).
const WEATHER: int = 31
