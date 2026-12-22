extends GutTest
## The log plays back a beat at a time, and a skip lands it all at once.

const KIND := PageantEvent.Kind

var _player: LogPlayer
var _heard: Array[PageantEvent] = []
var _done := [0]


func before_each() -> void:
	_player = autofree(LogPlayer.new())
	_player.beat = 0.25
	add_child(_player)
	_heard = []
	_done = [0]
	_player.event_played.connect(func(event: PageantEvent) -> void: _heard.append(event))
	_player.done.connect(func() -> void: _done[0] += 1)


func _log(kinds: Array) -> Array[PageantEvent]:
	var log: Array[PageantEvent] = []
	for index in kinds.size():
		log.append(PageantEvent.of(kinds[index], Vector2i(index, 0)))
	return log


func test_events_arrive_in_order_one_per_beat() -> void:
	var log := _log([KIND.BLIGHTED, KIND.BLIGHTED, KIND.BLIGHTED])
	_player.play(log)
	assert_eq(_heard, [log[0]] as Array[PageantEvent])
	_player._process(0.1)
	assert_eq(_heard.size(), 1, "not yet a beat")
	_player._process(0.15)
	assert_eq(_heard, log.slice(0, 2))
	_player._process(0.25)
	assert_eq(_heard, log)
	assert_true(_player.is_playing(), "the last event still has its beat")
	_player._process(0.25)
	assert_false(_player.is_playing())
	assert_eq(_done[0], 1)


func test_bookkeeping_events_take_no_beat() -> void:
	var log := _log([KIND.ROUND_STARTED, KIND.BLIGHTED, KIND.DRAWN, KIND.ENDED])
	_player.play(log)
	assert_eq(_heard, log.slice(0, 2))
	_player._process(0.25)
	assert_eq(_heard, log)
	assert_false(_player.is_playing())
	assert_eq(_done[0], 1)


func test_finish_emits_the_rest_at_once_and_done_once() -> void:
	var log := _log([KIND.BLIGHTED, KIND.PLACED, KIND.FLIPPED])
	_player.play(log)
	_player.finish()
	assert_eq(_heard, log)
	assert_eq(_done[0], 1)
	assert_false(_player.is_playing())
	_player._process(1.0)
	_player.finish()
	assert_eq(_heard.size(), 3)
	assert_eq(_done[0], 1)


func test_an_empty_log_is_done_at_once() -> void:
	_player.play([] as Array[PageantEvent])
	assert_eq(_done[0], 1)
	assert_false(_player.is_playing())


func test_a_zero_beat_plays_everything_at_once() -> void:
	_player.beat = 0.0
	var log := _log([KIND.BLIGHTED, KIND.PLACED])
	_player.play(log)
	assert_eq(_heard, log)
	assert_eq(_done[0], 1)
