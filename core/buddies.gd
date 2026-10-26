## The buddy list's shared rules and wire values (social.md "Buddy list"; ui-windows.md 52): the default
## group, the list and blacklist capacities, the longest group name and a buddy's channel while offline. The lists
## themselves live on the server ([ServerBuddies]).
class_name Buddies
extends RefCounted

const DEFAULT_GROUP: String = "Default Group"
## The live capacity (the server's byte; ui-windows.md 52).
const DEFAULT_CAPACITY: int = 50
const BLACKLIST_CAPACITY: int = 100
const GROUP_NAME_MAX: int = 16
## A buddy's channel when it isn't online to you.
const OFFLINE: int = -1
