## CRand32 (core/crand32.gd): Nexon's three combined Tausworthe generators (v83 0x4165EC). Every
## mob decision and damage roll replays from this exact sequence, so the outputs are pinned.
extends "res://test/fixtures/cw_test.gd"


func draw(generator: CRand32, count: int) -> Array[int]:
	var values: Array[int] = []
	for index: int in count:
		values.append(generator.next())
	return values


func test_sequence_from_mixed_seeds() -> void:
	var generator := CRand32.new(0x12345678, 0x9ABCDEF0, 0x0FEDCBA9)
	assert_eq(
		draw(generator, 8),
		[
			2045013013,
			3842680496,
			2636483017,
			3428714965,
			2986911286,
			4236330237,
			2906252973,
			2625957421,
		],
	)
	assert_eq(
		[generator.seed1, generator.seed2, generator.seed3],
		[979853633, 2189240652, 614376992],
	)


func test_sequence_from_all_ones() -> void:
	var generator := CRand32.new(0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF)
	assert_eq(
		draw(generator, 8),
		[4292878208, 33547391, 3354951646, 2151358463, 1048561504, 1983383550, 255980, 838758583],
	)
	assert_eq([generator.seed1, generator.seed2, generator.seed3], [3254648944, 192, 4026560519])


## Seeds below each generator's low-bit mask collapse to zero (a property of Tausworthe steps).
func test_tiny_seeds_degenerate_to_zero() -> void:
	assert_eq(draw(CRand32.new(1, 2, 3), 4), [0, 0, 0, 0])


## All-zero seeds (the default arguments) would give 0 forever, so debug builds
## refuse them (B13, a0a0354).
func test_all_zero_seeds_are_refused() -> void:
	# With a debugger attached (-d) a failed assert stops at the debug> prompt
	# instead of raising an error, so the run would never end.
	if EngineDebugger.is_active():
		pending("asserts break into the debugger under -d")
		return
	var generator := CRand32.new()
	if OS.is_debug_build():
		assert_engine_error("CRand32 seeds of all 0 only ever give 0.")
	generator.set_seeds(5, 6, 7)
	assert_eq([generator.seed1, generator.seed2, generator.seed3], [5, 6, 7])


func test_seeds_are_masked_to_32_bits() -> void:
	var generator := CRand32.new(-1, -2, -3)
	assert_eq(
		[generator.seed1, generator.seed2, generator.seed3],
		[0xFFFFFFFF, 0xFFFFFFFE, 0xFFFFFFFD],
	)
	assert_eq(draw(generator, 3), [4292878208, 33547391, 3354951646])
	assert_eq([generator.seed1, generator.seed2, generator.seed3], [524225, 4294934528, 939524127])
	var wide := CRand32.new(0x1FFFFFFFF, 0, 0)
	assert_eq(wide.seed1, 0xFFFFFFFF)


func test_outputs_stay_unsigned_32_bit() -> void:
	var generator := CRand32.new(0xDEADBEEF, 0xCAFEBABE, 0x8BADF00D)
	for value: int in draw(generator, 200):
		assert_between(value, 0, 0xFFFFFFFF)


func test_same_seeds_give_the_same_sequence() -> void:
	var first: Array[int] = draw(CRand32.new(0xDEADBEEF, 0xCAFEBABE, 0x8BADF00D), 50)
	var second: Array[int] = draw(CRand32.new(0xDEADBEEF, 0xCAFEBABE, 0x8BADF00D), 50)
	assert_eq(first, second)
	assert_snapshot("core/crand32_deadbeef_50", first)


## ClientRandom.reseed restarts the four client generators in place from one
## seed (a0a0354): the same seed gives the same draws, and the generators keep
## their identity (callers hold them).
func test_client_random_reseed_is_repeatable() -> void:
	var generators: Array[CRand32] = [
		ClientRandom.attacks,
		ClientRandom.character,
		ClientRandom.damage,
		ClientRandom.damage_taken,
	]
	var saved: Array[Array] = []
	for generator: CRand32 in generators:
		saved.append([generator.seed1, generator.seed2, generator.seed3])
	ClientRandom.reseed(5)
	var first: Array = generators.map(
		func(generator: CRand32) -> Array:
			return draw(generator, 3),
	)
	ClientRandom.reseed(5)
	var again: Array = generators.map(
		func(generator: CRand32) -> Array:
			return draw(generator, 3),
	)
	assert_eq(again, first)
	assert_same(ClientRandom.damage, generators[2], "reseeded in place")
	assert_ne(first[0], first[1], "each generator gets its own seeds")
	assert_snapshot("core/client_random_reseed_5", first)
	for index: int in generators.size():
		generators[index].set_seeds(saved[index][0], saved[index][1], saved[index][2])
