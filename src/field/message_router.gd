## Hands the server's messages to their handlers by op: every handler registered for a message's op runs, in the
## order they were registered; a message nobody registered for is dropped. The field registers its clients and its
## own handlers in a fixed order, so a message that several parts watch (the Cash Shop closing on SET_FIELD before
## the field moves) reaches them in that order.
class_name MessageRouter
extends RefCounted

## Handlers by op, in registration order.
var _handlers: Dictionary[int, Array] = { }


## Registers [param handler] (called with the message) for [param op], after those already registered for it.
func on(op: int, handler: Callable) -> void:
	(_handlers.get_or_add(op, []) as Array).append(handler)


## Whether anything handles [param op].
func handles(op: int) -> bool:
	return _handlers.has(op)


## Hands [param message] to every handler of its op, in registration order.
func dispatch(message: Dictionary) -> void:
	for handler: Callable in _handlers.get(int(message["op"]), []):
		handler.call(message)
