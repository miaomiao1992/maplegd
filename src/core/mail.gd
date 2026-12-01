## The Mailbox's shared wire values ("Maple Home Delivery"; ui-windows.md 77-79): the mail types. The mail itself
## lives on the server ([ServerMail]).
class_name Mail
extends RefCounted

## Mail types (how the client shows them): an item, mesos, EXP, a letter.
const TYPE_ITEM: int = 1
const TYPE_MESOS: int = 4
const TYPE_EXP: int = 5
const TYPE_LETTER: int = 7
