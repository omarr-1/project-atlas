class_name SimClock
extends Node
## Central simulation clock. Advances the city in fixed one-day steps, independent of frame rate.
## Systems listen to day_passed / month_passed; nothing in the simulation uses frame delta.

signal day_passed(day: int)
signal month_passed(day: int)
signal speed_changed(speed: int)

## Seconds of real time per game day at 1x.
const SECONDS_PER_DAY := 1.0
const SPEEDS := [0.0, 1.0, 2.0, 4.0]
const START_UNIX := 1893456000  # 1 January 2030

var day: int = 0
var speed: int = 1
var _acc: float = 0.0
var _last_month: int = 1


func _process(delta: float) -> void:
	if speed == 0:
		return
	_acc += delta * SPEEDS[speed]
	# Cap the catch-up so a frame hitch can't run hundreds of days at once.
	var steps := 0
	while _acc >= SECONDS_PER_DAY and steps < 8:
		_acc -= SECONDS_PER_DAY
		step()
		steps += 1


## Advances exactly one day (also used by tests).
func step() -> void:
	day += 1
	day_passed.emit(day)
	var m := int(date_dict().month)
	if m != _last_month:
		_last_month = m
		month_passed.emit(day)


func set_speed(s: int) -> void:
	speed = clampi(s, 0, SPEEDS.size() - 1)
	speed_changed.emit(speed)


func toggle_pause() -> void:
	set_speed(1 if speed == 0 else 0)


func date_dict() -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(START_UNIX + day * 86400)


func date_text() -> String:
	var d := date_dict()
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d" % [d.day, months[int(d.month) - 1], d.year]
