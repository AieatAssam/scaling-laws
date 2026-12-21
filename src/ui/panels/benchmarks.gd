class_name BenchmarksPanel
extends Control
## Keep the order stable while scrolling. Re-rank on entry or a filter change.

const FILTERS := ["Near", "Sets", "Earned", "All"]
var _filter := "Near"
var _rows := {}
var _count: Label
var _total: ProgressBar
var _list: VBoxContainer
var _scroll: DragScroll
var _empty: Label
var _last_count := -1
var _unread := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	margin.add_child(page)
	_count = PanelKit.label("", PanelKit.GOLD)
	_count.theme_type_variation = &"MicroLabel"
	page.add_child(_count)
	_total = PanelKit.bar(PanelKit.AMBER)
	_total.max_value = Content.get_all("benchmarks").size()
	_total.custom_minimum_size.y = 5
	page.add_child(_total)
	var filters := HBoxContainer.new()
	page.add_child(filters)
	var group := ButtonGroup.new()
	for key in FILTERS:
		var b := PanelKit.button(key, _select.bind(key))
		b.theme_type_variation = &"MicroButton"
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = key == _filter
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		filters.add_child(b)
	_scroll = DragScroll.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	_empty = PanelKit.caption()
	_list.add_child(_empty)
	Game.benchmark_unlocked.connect(func(_id: String, _badge: String) -> void:
		_unread = not is_visible_in_tree())
	visibility_changed.connect(_open)
	var tm := Timer.new()
	tm.wait_time = 0.5
	tm.timeout.connect(_refresh)
	add_child(tm)
	tm.start()
	_open()


func _open() -> void:
	if is_visible_in_tree():
		_unread = false
		_select(_filter)


func _select(key: String) -> void:
	_filter = key
	_scroll.scroll_vertical = 0
	_last_count = -1
	_refresh()


func _row(d) -> Dictionary:
	var card := PanelKit.card()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var slot := VBoxContainer.new()
	slot.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(slot)
	var badge := TextureRect.new()
	badge.texture = Fx.tex("res://assets/badges/%s.png" % d.badge, Vector2i(48, 48))
	badge.custom_minimum_size = Vector2(48, 48)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slot.add_child(badge)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var title := PanelKit.label(d.title, PanelKit.BRIGHT)
	title.theme_type_variation = &"MicroLabel"
	text.add_child(title)
	var detail := PanelKit.caption()
	text.add_child(detail)
	var bar := PanelKit.bar(PanelKit.TEAL)
	bar.custom_minimum_size.y = 6
	text.add_child(bar)
	var reward := PanelKit.caption()
	reward.add_theme_color_override("font_color", PanelKit.col(PanelKit.GOLD))
	text.add_child(reward)
	var pin := PanelKit.button("Pin", _pin.bind(d.id))
	pin.theme_type_variation = &"MicroButton"
	pin.custom_minimum_size = Vector2(58, 44)
	pin.size_flags_horizontal = Control.SIZE_SHRINK_END
	pin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pin)
	Tip.attach(slot, Callable(self, "_tip").bind(d.id))
	_list.add_child(card)
	return {"card": card, "badge": badge, "title": title, "detail": detail, "bar": bar,
		"reward": reward, "pin": pin, "def": d}


func _pin(id: String) -> void:
	var s: GameState = Game.state
	if id in s.persist["benchmarks"]:
		return
	s.persist["tracked_benchmark"] = "" if s.persist.get("tracked_benchmark", "") == id else id
	Game.save_now()
	_refresh()


func _tip(id: String) -> String:
	var d = Content.get_def("benchmarks", id)
	if id in Game.state.persist["benchmarks"]:
		return "%s\n%s\n%s" % [d.title, d.description, d.reward_text()]
	return "%s\n%s\nPin to show the next step above the lab." % [d.title, PanelText.conditions(d.conditions)]


func _rank(s: GameState) -> void:
	var earned: Array = s.persist["benchmarks"]
	_last_count = earned.size()
	var ranked := []
	var scores := {}
	for d in Content.get_all("benchmarks"):
		var got: bool = d.id in earned
		if _filter == "Earned" and not got:
			continue
		if _filter == "Sets" and not d.conditions.all(func(c): return c.type == "benchmark_unlocked"):
			continue
		if _filter == "Near" and (got or not Rules.benchmark_available(s, d)):
			continue
		if _filter == "Near":
			scores[d.id] = Rules.benchmark_progress(s, d)
			if d.id == s.persist.get("tracked_benchmark", ""):
				scores[d.id] = 2.0
		ranked.append(d)
	if _filter == "Near":
		ranked.sort_custom(func(a, b): return scores[a.id] > scores[b.id] if scores[a.id] != scores[b.id] else a.id < b.id)
		ranked = ranked.slice(0, 8)
	elif _filter == "Sets":
		ranked.sort_custom(func(a, b):
			if (a.order > 0) != (b.order > 0):
				return a.order > 0
			return a.order < b.order)
	elif _filter == "Earned":
		ranked.sort_custom(func(a, b): return earned.find(a.id) > earned.find(b.id))
	for r in _rows.values():
		r.card.hide()
	for i in ranked.size():
		var d = ranked[i]
		if not _rows.has(d.id):
			_rows[d.id] = _row(d)
		var card: Control = _rows[d.id].card
		card.show()
		_list.move_child(card, i)
	_empty.visible = ranked.is_empty()
	_empty.text = "No badges yet. Own five laptops to earn one." if _filter == "Earned" else "All available goals complete."


func _refresh() -> void:
	if not is_visible_in_tree():
		return
	var s: GameState = Game.state
	var earned: Array = s.persist["benchmarks"]
	if _last_count != earned.size():
		_rank(s)
	_count.text = "Achievements   %d / %d" % [earned.size(), int(_total.max_value)]
	_total.value = earned.size()
	for id in _rows:
		var r: Dictionary = _rows[id]
		if not r.card.visible:
			continue
		var d = r.def
		var got: bool = id in earned
		r.pin.visible = not got
		r.pin.text = "Unpin" if s.persist.get("tracked_benchmark", "") == id else "Pin"
		r.badge.modulate = Color.WHITE if got else Color(0.65, 0.71, 0.85)
		r.bar.visible = not got
		r.reward.visible = got or id.begins_with("beacon_")
		r.reward.text = d.reward_text() if r.reward.visible else ""
		if got:
			r.title.text = d.title
			r.detail.text = d.description
			continue
		var p := Rules.benchmark_progress(s, d)
		r.bar.value = p * 100.0
		r.title.text = "%s  %d%%" % [d.title, floori(p * 100.0)]
		var lines := PackedStringArray()
		for c in d.conditions:
			var step := PanelText.condition_now(s, c)
			if c.type == "benchmark_unlocked":
				var part = Content.get_def("benchmarks", c.id)
				step.text = part.title if step.met else PanelText.next_requirement(s, part)
			var mark := "+ " if step.met else "- "
			lines.append((mark if d.conditions.size() > 1 else "") + str(step.text))
		r.detail.text = "\n".join(lines)


func is_unlocked() -> bool:
	return true


func wants_attention() -> bool:
	return _unread
