## Memory check across map changes: enters a Classic World field, warps through [param count] converted maps (every
## converted map in id order by default), and prints the static memory, texture memory and object count after each
## change, then the totals. With asset eviction per field the numbers should level off instead of growing with
## every map visited.
##
## With [param cycle], it goes round the first [param cycle] maps instead, so the server keeps only those fields and
## any growth left is the client's.
##
## Run with (a window, so textures are counted): godot --path <project> --script res://debug/map_memory_test.gd --
##     [count] [seconds per map] [cycle]
extends SceneTree

const ASSET_ROOT: String = "res://assets_cw"
## Henesys.
const FIRST_MAP: int = 10001000

var _field: Node2D
var _maps: Array[int] = []
var _index: int = -1
var _count: int = 0
var _dwell_ms: int = 1500
var _next_ms: int = 0
var _first_static: float = 0.0
var _peak_static: float = 0.0


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	for file: String in DirAccess.get_files_at(ASSET_ROOT + "/map/map"):
		if file.ends_with(".tres"):
			_maps.append(int(file.get_basename()))
	_maps.sort()
	_dwell_ms = int(float(arguments[1]) * 1000.0) if arguments.size() > 1 else _dwell_ms
	if arguments.size() > 2:
		var cycle: Array[int] = _maps.slice(0, int(arguments[2]))
		_maps.clear()
		for index: int in int(arguments[0]):
			_maps.append(cycle[index % cycle.size()])
	_count = mini(int(arguments[0]), _maps.size()) if not arguments.is_empty() else _maps.size()
	_field = load("res://field/field.gd").new()
	_field.set(&"asset_root", ASSET_ROOT)
	_field.set(&"show_debug", false)
	_field.set(&"map_id", FIRST_MAP)
	root.add_child(_field)
	_next_ms = Time.get_ticks_msec() + 3000


func _process(_delta: float) -> bool:
	var now: int = Time.get_ticks_msec()
	if now < _next_ms:
		return false
	if _index >= 0:
		_report(_maps[_index])
	_index += 1
	if _index >= _count:
		print(
			"first %.0f MB, peak %.0f MB, last %.0f MB static over %d maps"
			% [_first_static, _peak_static, _mb(Performance.MEMORY_STATIC), _count]
		)
		return true
	var server: GameServer = GameServer.get_local()
	if not server.sessions.is_empty():
		server.set_field(server.sessions[0], _maps[_index], "")
	_next_ms = now + _dwell_ms
	return false


func _report(map_id: int) -> void:
	var static_mb: float = _mb(Performance.MEMORY_STATIC)
	if _index == 0:
		_first_static = static_mb
	_peak_static = maxf(_peak_static, static_mb)
	# Server fields stay loaded EMPTY_FIELD_KEEP_MS after their last player leaves, so they count here too.
	print(
		"%3d map %09d: static %6.0f MB, textures %6.0f MB, objects %d, resources %d, server fields %d"
		% [
			_index,
			map_id,
			static_mb,
			_mb(Performance.RENDER_TEXTURE_MEM_USED),
			Performance.get_monitor(Performance.OBJECT_COUNT),
			Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			GameServer.get_local().fields.size(),
		]
	)


static func _mb(monitor: Performance.Monitor) -> float:
	return Performance.get_monitor(monitor) / 1048576.0
