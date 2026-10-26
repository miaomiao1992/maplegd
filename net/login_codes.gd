## The login side's wire codes (login-and-channels.md, characters.md): the results of logging in, the name check,
## creation, deletion and the character list / select, and the channel status values. The login itself is the
## server's ([LoginServer]).
class_name LoginCodes
extends RefCounted

## Login results (login-and-channels.md "Login" 2; the clone's own numbers, the client picks the notice).
enum LoginResult {
	OK = 0,
	BLOCKED_ID = 1,
	WRONG_PASSWORD = 2,
	NOT_REGISTERED = 3,
	ALREADY_LOGGED_IN = 4,
	TROUBLE = 5,
}
## Name check results (characters.md "Name rules").
enum NameResult {
	AVAILABLE = 0,
	IN_USE = 1,
	CANNOT_USE = 2,
	CANNOT_PROCESS = 3,
}
## Creation results (characters.md "Creation" 6).
enum CreateResult {
	OK = 0,
	NO_SLOTS = 1,
	TIMEOUT = 2,
	CANNOT_USE_NAME = 3,
	UNAVAILABLE_CLASS = 4,
	RESTRICTED = 5,
}
## Deletion results (characters.md "Deletion").
## HOUSE_OWNER: the account's last character in a world where it owns a house (housing.md 2; CW's result 66).
enum DeleteResult {
	RESERVED = 0,
	CANCELED = 1,
	## The old spelling of [constant CANCELED], kept until the tests use it.
	CANCELLED = 1,
	DELETED = 2,
	TOO_SOON = 3,
	FAILED = 4,
	HOUSE_OWNER = 5,
}
## Character list and select results.
enum SelectResult {
	OK = 0,
	FAILED = 1,
	DELETION_PENDING = 2,
}

## Channel status values (the channel status message).
enum ChannelStatus {
	NORMAL = 0,
	UNSELECTABLE = 1,
	CLOSED = 2,
}
