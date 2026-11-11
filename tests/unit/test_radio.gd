extends GutTest
## 무전 자막 큐와 스테이지 기록.


func after_each() -> void:
	Radio.clear()


func _line(text: String, duration: float = 0.0) -> RadioLine:
	var line: RadioLine = RadioLine.new()
	line.speaker = "시그널"
	line.text = text
	line.duration = duration
	return line


func test_lines_play_in_order() -> void:
	watch_signals(EventBus)
	Radio.say_all([_line("첫째", 1.0), _line("둘째", 1.0)] as Array[RadioLine])
	await wait_seconds(0.3)
	assert_eq(Radio.current_line().text, "첫째")
	assert_signal_emitted_with_parameters(EventBus, "radio_line_changed", ["시그널", "첫째"])
	await wait_seconds(1.0 + Radio.GAP_SECONDS)
	assert_eq(Radio.current_line().text, "둘째")
	await wait_seconds(1.3)
	assert_null(Radio.current_line())
	assert_false(Radio.is_speaking())
	assert_signal_emitted_with_parameters(EventBus, "radio_line_changed", ["", ""])


func test_auto_duration_grows_with_length() -> void:
	assert_gt(Radio.duration_of(_line("아주 긴 대사는 더 오래 떠 있어야 읽을 수 있다")), Radio.duration_of(_line("짧다")))
	assert_eq(Radio.duration_of(_line("고정", 3.0)), 3.0)


func test_clear_drops_queue_and_subtitle() -> void:
	Radio.say_all([_line("하나", 5.0), _line("둘", 5.0)] as Array[RadioLine])
	await wait_seconds(0.1)
	watch_signals(EventBus)
	Radio.clear()
	assert_false(Radio.is_speaking())
	assert_signal_emitted_with_parameters(EventBus, "radio_line_changed", ["", ""])


func test_stage_stats() -> void:
	var stats: StageStats = StageStats.new()
	assert_eq(stats.accuracy(), 0.0)
	stats.shots_fired = 40
	stats.shots_hit = 10
	stats.time = 605.4
	assert_almost_eq(stats.accuracy(), 0.25, 0.0001)
	assert_eq(stats.time_text(), "10:05")
