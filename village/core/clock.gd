extends Node
## 游戏时钟：默认现实 1 秒 = 游戏 1 分钟。区域、HUD、灯光都从这里读时间。

signal minute_changed(hour: int, minute: int)
signal day_changed(day: int)

var hour := 20.5
var day := 3
var minutes_per_second := 1.0
var paused := false
var _last_minute := -1


func _process(delta: float) -> void:
	if paused:
		return
	var before := hour
	hour = fposmod(hour + delta * minutes_per_second / 60.0, 24.0)
	if hour < before:
		day += 1
		day_changed.emit(day)
	var m := int(hour * 60.0)
	if m != _last_minute:
		_last_minute = m
		minute_changed.emit(int(hour), m % 60)


func set_hour(value: float) -> void:
	var next := fposmod(value, 24.0)
	hour = next
	_last_minute = -1


## 睡觉：拨到第二天的某个钟点。
func sleep_to(value: float) -> void:
	hour = fposmod(value, 24.0)
	_last_minute = -1
	day += 1
	day_changed.emit(day)
