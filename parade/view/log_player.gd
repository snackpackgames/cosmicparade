class_name LogPlayer
extends Node
## Plays a pageant's log back one event per beat, so a cascade reads as a sequence; `finish`
## lands everything left at once. Bookkeeping events take no beat. `done` comes once the last
## event's beat has passed.

signal event_played(event: PageantEvent)
signal done

const INSTANT: Array[PageantEvent.Kind] = [
	PageantEvent.Kind.ROUND_STARTED,
	PageantEvent.Kind.DRAWN,
	PageantEvent.Kind.ENDED,
]

@export var beat := 0.25

var _queue: Array[PageantEvent] = []
var _wait := 0.0
var _playing := false


## A new log first finishes the one still playing.
func play(log: Array[PageantEvent]) -> void:
	if _playing:
		finish()
	_queue = log.duplicate()
	_wait = 0.0
	_playing = true
	_emit_due()


func finish() -> void:
	if not _playing:
		return
	while not _queue.is_empty():
		event_played.emit(_queue.pop_front())
	_end()


func is_playing() -> bool:
	return _playing


func _process(delta: float) -> void:
	if not _playing:
		return
	_wait -= delta
	_emit_due()


func _emit_due() -> void:
	while _playing and _wait <= 0.0:
		if _queue.is_empty():
			_end()
			return
		var event: PageantEvent = _queue.pop_front()
		event_played.emit(event)
		if event.kind not in INSTANT:
			_wait += beat


func _end() -> void:
	_playing = false
	_queue = []
	done.emit()
