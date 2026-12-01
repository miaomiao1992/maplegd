## A small blocking PostgreSQL client in GDScript (the frontend/backend protocol 3.0 over TCP), enough for
## [PostgresStore]: password, MD5 or SCRAM-SHA-256 sign-in, then each [method query] as one extended-protocol round
## (Parse, Bind, Describe, Execute, Sync) with text parameters, so values never go into the SQL text. Results come
## back as rows of column name → value: integers as int, booleans as bool, json / jsonb through [JsonValue], the rest
## as String. No TLS: the server is meant to reach the database over a private (Docker) network.
class_name PostgresClient
extends RefCounted


## The result of one [method query].
class Result:
	var ok: bool = false
	var rows: Array[Dictionary] = []
	## The command tag ("INSERT 0 1", "UPDATE 2", …).
	var tag: String = ""
	var error: String = ""


	## The rows the command changed (the tag's last number; 0 when it has none).
	func get_affected() -> int:
		var parts: PackedStringArray = tag.split(" ")
		return int(parts[-1]) if parts.size() > 1 and parts[-1].is_valid_int() else 0


const PROTOCOL_VERSION: int = 196608
## How long a connect or one query may take before it is given up (ms).
const TIMEOUT_MS: int = 10000
## Type OIDs read as int, bool and JSON.
const INT_TYPES: Array[int] = [20, 21, 23, 26]
const BOOL_TYPE: int = 16
const JSON_TYPES: Array[int] = [114, 3802]
const AUTH_OK: int = 0
const AUTH_CLEARTEXT: int = 3
const AUTH_MD5: int = 5
const AUTH_SASL: int = 10
const AUTH_SASL_CONTINUE: int = 11
const AUTH_SASL_FINAL: int = 12
const SCRAM: String = "SCRAM-SHA-256"

var last_error: String = ""

var _tcp := StreamPeerTCP.new()
var _buffer := PackedByteArray()
var _host: String = ""
var _port: int = 5432
var _user: String = ""
var _password: String = ""
var _database: String = ""


## Connects and signs in; false (with [member last_error]) when it can't.
func connect_to(host: String, port: int, user: String, password: String, database: String) -> bool:
	_host = host
	_port = port
	_user = user
	_password = password
	_database = database
	return _open()


## Whether the connection is up.
func is_open() -> bool:
	_tcp.poll()
	return _tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED


## Runs [param sql] with [param params] ($1, $2, …: ints, bools, Strings, null, or dictionaries / arrays sent as
## JSON). Reconnects once when the connection dropped.
func query(sql: String, params: Array = []) -> Result:
	if not is_open() and not _open():
		var failed := Result.new()
		failed.error = last_error
		return failed
	var result: Result = _run(sql, params)
	if not result.ok and not is_open() and _open():
		result = _run(sql, params)
	if not result.ok:
		last_error = result.error
	return result


func close() -> void:
	if is_open():
		_send(&"X", PackedByteArray())
	_tcp.disconnect_from_host()


func _open() -> bool:
	_tcp = StreamPeerTCP.new()
	_buffer = PackedByteArray()
	var address: String = _host if _host.is_valid_ip_address() else IP.resolve_hostname(_host)
	if address.is_empty() or _tcp.connect_to_host(address, _port) != OK:
		return _fail("Couldn't reach the database at %s:%d." % [_host, _port])
	var deadline: int = Time.get_ticks_msec() + TIMEOUT_MS
	while _tcp.get_status() == StreamPeerTCP.STATUS_CONNECTING and Time.get_ticks_msec() < deadline:
		_tcp.poll()
		OS.delay_msec(1)
	if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return _fail("Couldn't connect to the database at %s:%d." % [_host, _port])
	_tcp.set_no_delay(true)
	var startup := PackedByteArray()
	startup.append_array(_int32(PROTOCOL_VERSION))
	for pair: Array in [["user", _user], ["database", _database], ["client_encoding", "UTF8"]]:
		startup.append_array(_cstring(pair[0]))
		startup.append_array(_cstring(pair[1]))
	startup.append(0)
	var framed := _int32(startup.size() + 4)
	framed.append_array(startup)
	_tcp.put_data(framed)
	return _sign_in()


## The sign-in exchange, up to the first ReadyForQuery.
func _sign_in() -> bool:
	var scram: Dictionary = { }
	while true:
		var message: Array = _read_message()
		if message.is_empty():
			return _fail("The database closed the connection while signing in.")
		var type: String = message[0]
		var body: PackedByteArray = message[1]
		match type:
			"R":
				var code: int = _be32(body, 0)
				match code:
					AUTH_OK:
						pass
					AUTH_CLEARTEXT:
						_send(&"p", _cstring(_password))
					AUTH_MD5:
						var inner: String = _md5_hex((_password + _user).to_utf8_buffer())
						var outer := inner.to_utf8_buffer()
						outer.append_array(body.slice(4, 8))
						_send(&"p", _cstring("md5" + _md5_hex(outer)))
					AUTH_SASL:
						if not _read_cstrings(body.slice(4)).has(SCRAM):
							return _fail("The database offers no SCRAM-SHA-256 sign-in.")
						scram = _scram_first()
					AUTH_SASL_CONTINUE:
						if not _scram_final(scram, body.slice(4).get_string_from_utf8()):
							return false
					AUTH_SASL_FINAL:
						if body.slice(4).get_string_from_utf8() != "v=" + str(scram.get("server_signature", "")):
							return _fail("The database's SCRAM signature didn't match.")
					_:
						return _fail("The database asked for an unsupported sign-in (%d)." % code)
			"E":
				return _fail(_error_text(body))
			"Z":
				return true
	return false


## Sends the SCRAM client-first message; returns the exchange's state.
func _scram_first() -> Dictionary:
	var nonce: String = Marshalls.raw_to_base64(Crypto.new().generate_random_bytes(18))
	var first_bare: String = "n=,r=" + nonce
	var payload := _cstring(SCRAM)
	var client_first: PackedByteArray = ("n,," + first_bare).to_utf8_buffer()
	payload.append_array(_int32(client_first.size()))
	payload.append_array(client_first)
	_send(&"p", payload)
	return { "nonce": nonce, "first_bare": first_bare }


## Answers the server-first message [param server_first] with the proof; stores the expected server signature.
func _scram_final(scram: Dictionary, server_first: String) -> bool:
	var fields: Dictionary = { }
	for part: String in server_first.split(","):
		if part.length() > 2:
			fields[part.substr(0, 1)] = part.substr(2)
	var nonce: String = str(fields.get("r", ""))
	if not nonce.begins_with(str(scram["nonce"])) or not fields.has("s") or not fields.has("i"):
		return _fail("The database sent a bad SCRAM challenge.")
	var salted: PackedByteArray = _pbkdf2(
		_password.to_utf8_buffer(),
		Marshalls.base64_to_raw(str(fields["s"])),
		int(fields["i"]),
	)
	var client_key: PackedByteArray = _hmac(salted, "Client Key".to_utf8_buffer())
	var stored_key: PackedByteArray = _sha256(client_key)
	var final_bare: String = "c=biws,r=" + nonce
	var auth_message: String = "%s,%s,%s" % [scram["first_bare"], server_first, final_bare]
	var signature: PackedByteArray = _hmac(stored_key, auth_message.to_utf8_buffer())
	var proof := PackedByteArray()
	for index: int in client_key.size():
		proof.append(client_key[index] ^ signature[index])
	var server_key: PackedByteArray = _hmac(salted, "Server Key".to_utf8_buffer())
	scram["server_signature"] = Marshalls.raw_to_base64(_hmac(server_key, auth_message.to_utf8_buffer()))
	_send(&"p", (final_bare + ",p=" + Marshalls.raw_to_base64(proof)).to_utf8_buffer())
	return true


func _run(sql: String, params: Array) -> Result:
	var result := Result.new()
	var parse := _cstring("")
	parse.append_array(_cstring(sql))
	parse.append_array(_int16(0))
	_send(&"P", parse)
	var bind := _cstring("")
	bind.append_array(_cstring(""))
	bind.append_array(_int16(0))
	bind.append_array(_int16(params.size()))
	for param: Variant in params:
		if param == null:
			bind.append_array(_int32(-1))
			continue
		var bytes: PackedByteArray = _param_text(param).to_utf8_buffer()
		bind.append_array(_int32(bytes.size()))
		bind.append_array(bytes)
	bind.append_array(_int16(0))
	_send(&"B", bind)
	var describe := PackedByteArray([ord("P")])
	describe.append_array(_cstring(""))
	_send(&"D", describe)
	var execute := _cstring("")
	execute.append_array(_int32(0))
	_send(&"E", execute)
	_send(&"S", PackedByteArray())
	var columns: Array = []
	result.ok = true
	while true:
		var message: Array = _read_message()
		if message.is_empty():
			result.ok = false
			result.error = "The database connection was lost."
			return result
		var body: PackedByteArray = message[1]
		match str(message[0]):
			"T":
				columns = _read_columns(body)
			"D":
				result.rows.append(_read_row(body, columns))
			"C":
				result.tag = body.get_string_from_utf8()
			"E":
				result.ok = false
				result.error = _error_text(body)
			"Z":
				return result
	return result


func _param_text(param: Variant) -> String:
	match typeof(param):
		TYPE_BOOL:
			return "true" if param else "false"
		TYPE_DICTIONARY, TYPE_ARRAY:
			return JsonValue.stringify(param)
	return str(param)


## RowDescription: [name, type oid] per column.
func _read_columns(body: PackedByteArray) -> Array:
	var columns: Array = []
	var count: int = _be16(body, 0)
	var at: int = 2
	for index: int in count:
		var end: int = body.find(0, at)
		var column_name: String = body.slice(at, end).get_string_from_utf8()
		at = end + 1
		columns.append([column_name, _be32(body, at + 6)])
		at += 18
	return columns


func _read_row(body: PackedByteArray, columns: Array) -> Dictionary:
	var row: Dictionary = { }
	var count: int = _be16(body, 0)
	var at: int = 2
	for index: int in count:
		var length: int = _be32(body, at)
		at += 4
		var column: Array = columns[index] if index < columns.size() else [str(index), 0]
		if length < 0:
			row[column[0]] = null
			continue
		var text: String = body.slice(at, at + length).get_string_from_utf8()
		at += length
		var type: int = int(column[1])
		if type in INT_TYPES:
			row[column[0]] = int(text)
		elif type == BOOL_TYPE:
			row[column[0]] = text == "t"
		elif type in JSON_TYPES:
			row[column[0]] = JsonValue.parse(text)
		else:
			row[column[0]] = text
	return row


## The message's text from an ErrorResponse body.
func _error_text(body: PackedByteArray) -> String:
	var fields: Dictionary = { }
	var at: int = 0
	while at < body.size() and body[at] != 0:
		var code: String = char(body[at])
		var end: int = body.find(0, at + 1)
		fields[code] = body.slice(at + 1, end).get_string_from_utf8()
		at = end + 1
	return "%s: %s" % [fields.get("C", "?"), fields.get("M", "unknown database error")]


## The next message as [type, body], or [] when the connection closed or timed out.
func _read_message() -> Array:
	if not _fill(5):
		return []
	var type: String = char(_buffer[0])
	var length: int = _be32(_buffer, 1)
	if not _fill(1 + length):
		return []
	var body: PackedByteArray = _buffer.slice(5, 1 + length)
	_buffer = _buffer.slice(1 + length)
	return [type, body]


## Waits until the buffer holds [param count] bytes.
func _fill(count: int) -> bool:
	var deadline: int = Time.get_ticks_msec() + TIMEOUT_MS
	while _buffer.size() < count:
		_tcp.poll()
		if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return false
		var available: int = _tcp.get_available_bytes()
		if available > 0:
			var got: Array = _tcp.get_partial_data(available)
			if int(got[0]) != OK:
				return false
			_buffer.append_array(got[1])
		elif Time.get_ticks_msec() > deadline:
			return false
		else:
			OS.delay_usec(200)
	return true


func _send(type: StringName, body: PackedByteArray) -> void:
	var framed := PackedByteArray([ord(String(type))])
	framed.append_array(_int32(body.size() + 4))
	framed.append_array(body)
	_tcp.put_data(framed)


func _fail(message: String) -> bool:
	last_error = message
	_tcp.disconnect_from_host()
	return false


static func _read_cstrings(bytes: PackedByteArray) -> PackedStringArray:
	var strings := PackedStringArray()
	var at: int = 0
	while at < bytes.size() and bytes[at] != 0:
		var end: int = bytes.find(0, at)
		strings.append(bytes.slice(at, end).get_string_from_utf8())
		at = end + 1
	return strings


static func _pbkdf2(password: PackedByteArray, salt: PackedByteArray, iterations: int) -> PackedByteArray:
	var block: PackedByteArray = salt.duplicate()
	block.append_array(_int32(1))
	var previous: PackedByteArray = _hmac(password, block)
	var result: PackedByteArray = previous.duplicate()
	for iteration: int in iterations - 1:
		previous = _hmac(password, previous)
		for index: int in result.size():
			result[index] ^= previous[index]
	return result


static func _hmac(key: PackedByteArray, message: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, key, message)


static func _sha256(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()


static func _md5_hex(bytes: PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_MD5)
	context.update(bytes)
	return context.finish().hex_encode()


static func _cstring(text: String) -> PackedByteArray:
	var bytes: PackedByteArray = text.to_utf8_buffer()
	bytes.append(0)
	return bytes


static func _int32(value: int) -> PackedByteArray:
	return PackedByteArray([(value >> 24) & 0xFF, (value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF])


static func _int16(value: int) -> PackedByteArray:
	return PackedByteArray([(value >> 8) & 0xFF, value & 0xFF])


static func _be32(bytes: PackedByteArray, at: int) -> int:
	var value: int = (bytes[at] << 24) | (bytes[at + 1] << 16) | (bytes[at + 2] << 8) | bytes[at + 3]
	return value - 0x100000000 if value >= 0x80000000 else value


static func _be16(bytes: PackedByteArray, at: int) -> int:
	return (bytes[at] << 8) | bytes[at + 1]
