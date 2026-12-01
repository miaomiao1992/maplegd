## Where the server keeps accounts and characters between sessions (Phase 5 step 3): [SqliteStore] (a file, for
## playing in the editor) or [PostgresStore] (the hosted server), both on the [StoreSchema] tables. A character's
## record is {"id", "account_id", "world", "name", "data"}: "data" is [method ServerCharacter.to_data]'s plain
## dictionary (split into the tables by [CharacterRows]).
## Accounts are {"id", "name", "password_hash", "salt", "data"} (their own data: storage, Maple Points; step 4).
@abstract
class_name CharacterStore
extends RefCounted


## The character named [param character_name] (any case), or an empty dictionary.
@abstract func find_character(character_name: String) -> Dictionary


## The character with id [param character_id], or an empty dictionary.
@abstract func get_character(character_id: int) -> Dictionary


## The characters of [param account_id] in [param world], oldest first.
@abstract func list_characters(account_id: int, world: int) -> Array[Dictionary]


## Makes a character record and returns its id (0 when the name is taken or the write fails).
@abstract func create_character(account_id: int, world: int, character_name: String, data: Dictionary) -> int


## Saves character [param character_id]'s [param data] (also its level, job and map for listings).
@abstract func save_character(character_id: int, data: Dictionary) -> bool


## Deletes character [param character_id].
@abstract func delete_character(character_id: int) -> bool


## The account named [param account_name] (any case), or an empty dictionary.
@abstract func find_account(account_name: String) -> Dictionary


## The account with id [param account_id], or an empty dictionary.
@abstract func get_account(account_id: int) -> Dictionary


## Makes an account and returns its id (0 when the name is taken or the write fails).
@abstract func create_account(account_name: String, password_hash: String, salt: String) -> int


## Sets whether account [param account_id] is a GM (admin): its own column, editable in the database directly.
@abstract func set_account_gm(account_id: int, gm: bool) -> bool


## Saves account [param account_id]'s own [param data] (its "gm" and "beta" flags aren't part of it: they are
## columns, [method set_account_gm]; beta is set only in the database).
@abstract func save_account(account_id: int, data: Dictionary) -> bool


## The houses of [param world] (decomp/spec/housing.md: one per account), each its record ([ServerHousing]).
@abstract func list_houses(world: int) -> Array[Dictionary]


## Saves account [param account_id]'s house in [param world] ({} removes it).
@abstract func save_house(account_id: int, world: int, data: Dictionary) -> bool


## Keeps a user report (social.md "Report" 6: the server only stores it): {"reporter_id", "reporter", "reported",
## "reason", "details", "records", "channel", "map_id"}.
@abstract func save_report(report: Dictionary) -> bool


## Closes the store.
@abstract func close() -> void
