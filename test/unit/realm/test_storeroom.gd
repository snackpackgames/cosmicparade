extends GutTest
## https://github.com/snackpackgames/cosmicparade/issues/332

const STOOL := preload("res://data/realm/furniture/mushroom_stool.tres")
const BENCH := preload("res://data/realm/furniture/fern_bench.tres")
const STONE := preload("res://data/realm/furniture/standing_stone.tres")
const ALTAR := preload("res://data/realm/altar/altar.tres")


func _stool_and_bench() -> StoreroomSet:
	var storeroom_set := StoreroomSet.new()
	storeroom_set.pieces = [STOOL, BENCH]
	storeroom_set.amounts = [3, 1]
	return storeroom_set


func _store() -> Storeroom:
	return Storeroom.starting(_stool_and_bench())


func test_starting_counts_each_listed_piece() -> void:
	var store := _store()
	assert_eq(store.count(STOOL), 3)
	assert_eq(store.count(BENCH), 1)
	assert_eq(store.total(), 4)


func test_take_removes_one_and_refuses_at_zero() -> void:
	var store := _store()
	assert_true(store.take(BENCH))
	assert_false(store.take(BENCH))
	assert_eq(store.count(BENCH), 0)


func test_add_has_no_capacity() -> void:
	var store := _store()
	store.add(STOOL, 100)
	assert_eq(store.count(STOOL), 103)


func test_an_unlisted_piece_is_not_held_until_added() -> void:
	var store := _store()
	assert_false(store.holds(ALTAR))
	store.add(ALTAR)
	assert_true(store.holds(ALTAR))
	assert_eq(store.entries().back(), ALTAR)


func test_refill_resets_listed_counts_only() -> void:
	var store := _store()
	store.take(STOOL)
	store.take(STOOL)
	store.add(STONE)
	store.refill(_stool_and_bench())
	assert_eq(store.count(STOOL), 3)
	assert_eq(store.count(STONE), 1)


func test_changed_fires_on_change_but_not_on_refusal() -> void:
	var store := _store()
	watch_signals(store)
	store.take(BENCH)
	var emitted: int = get_signal_emit_count(store, "changed")
	assert_eq(emitted, 1)
	store.take(BENCH)
	assert_eq(get_signal_emit_count(store, "changed"), emitted)


func test_entries_is_a_copy() -> void:
	var store := _store()
	store.entries().clear()
	assert_eq(store.entries().size(), 2)
