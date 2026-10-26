## The Beauty Album's shared rules and wire codes (items.md "Beauty, crates and stamps" 5, 10): the requests of
## [constant Packet.BEAUTY_ALBUM], the tabs (0 hair, 1 face, 2 skin) with their slot counts, the films that open
## slots, the time between requests and the result codes. The album itself lives on the server
## ([ServerBeautyAlbum]).
class_name BeautyAlbum
extends RefCounted

const SAVE: int = 1
const APPLY: int = 2
const DELETE: int = 3
const FILM: int = 4
const TABS: Array[String] = [Beauty.HAIR, Beauty.FACE, Beauty.SKIN]
const MAX_SLOTS: Array[int] = [24, 24, 12]
const FREE_SLOTS: int = 3
## The films and the tab each opens a slot in (5554000 skin isn't sold).
const FILMS: Dictionary[int, int] = { 5553000: 0, 5552000: 1, 5554000: 2 }
const GAP_MS: int = 3000
## Results: 0 done; the others name their notice (items.md 10).
const OK: int = 0
const NOT_IN_TOWN: int = 6240
const IN_USE: int = 6241
const EMPTY: int = 6242
const NOT_OPEN: int = 6243
const FILMS_FULL: int = 6244
const NO_ITEM: int = 6246
const TOO_SOON: int = 261
const FILM_USED: int = 6248
