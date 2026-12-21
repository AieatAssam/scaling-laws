class_name ProducersPanel
extends Control
## Compute producers with a preview of the next locked tier.
## Each row: name, room thumbnail, owned count, output/s, progress to the next milestone, and one buy button.
## The x1 / x10 / MAX selector sets how many each buy button buys.
## Below the producers: launch squares (timed boosts with cooldowns), then lab upgrades, collapsed by default.

const AMOUNTS := [1, 10, AmountPicker.NEXT_MILESTONE, -1]   # -1 = max affordable
const ART := Vector2i(192, 128)          # room art on disk
const THUMB_SMALL := Vector2(60, 40)     # phone: compact room art, every texel stays whole
const THUMB_WIDE := Vector2(96, 64)      # desktop: 1/2
const WIDE_PANEL := 440.0                # panel width from which the wide thumbnails are used
const BUY_W := 120.0                    # fixed buy button width: "x10 12.3M" with the cash icon
const LAUNCH_W := 150.0

var _order: Array = []         # producer ids in tier order
var _rows := {}                # id -> {row, thumb, name, sub, bar, buy, def}
var _focus_row: HBoxContainer
var _guide: Label
var _result: Label
var _result_timer: Timer
var _picker: AmountPicker
var _buyable := false
var _launch_flow: HFlowContainer
var _launches := {}            # id -> {card, btn, bar, status, def}
var _upgrade_head: Button
var _upgrade_box: VBoxContainer
var _upgrade_owned: Label
var _upgrade_hint: Label
var _upgrades := {}            # id -> Button
var _upgrades_open := false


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

	_result = Label.new()
	_result.theme_type_variation = &"MicroDim"
	_result.clip_text = true
	_result.visible = false
	_result_timer = Timer.new()
	_result_timer.one_shot = true
	_result_timer.timeout.connect(func() -> void:
		_result.visible = false
		_guide.visible = true)
	add_child(_result_timer)

	_picker = AmountPicker.new().setup("Buy", AMOUNTS, "Buy")
	_picker.changed.connect(func(_a: int) -> void: _refresh())
	Game.layer_reset.connect(func(_layer: int, _gain: int) -> void:
		_result.visible = false
		_guide.visible = true
		_picker.select(1, false)
		_refresh())
	page.add_child(_picker)
	_guide = PanelKit.label("", PanelKit.CYAN, false)
	_guide.theme_type_variation = &"MicroLabel"
	_guide.clip_text = true
	page.add_child(_result)
	page.add_child(_guide)
	_focus_row = HBoxContainer.new()
	page.add_child(_focus_row)
	for key in Sim.FOCUS:
		var title := "%s +%d%%" % [key.capitalize(), roundi((Sim.FOCUS[key] - 1.0) * 100)]
		var choice := PanelKit.button(title, _choose_focus.bind(key))
		choice.theme_type_variation = &"MicroButton"
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_focus_row.add_child(choice)

	var scroll := DragScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for d in Content.get_all("producers"):
		_order.append(d.id)
		list.add_child(_row(d))
	_build_launches(list)
	_build_upgrades(list)

	var tm := Timer.new()
	tm.wait_time = 0.25
	tm.timeout.connect(_refresh)
	add_child(tm)
	tm.start()
	resized.connect(_fit_thumbs)
	_fit_thumbs()
	_refresh()


## Room thumbnails: full 2x size on desktop-width panels, half on phones.
func _fit_thumbs() -> void:
	var thumb_size := THUMB_WIDE if size.x >= WIDE_PANEL else THUMB_SMALL
	for id in _rows:
		(_rows[id]["thumb"] as TextureRect).custom_minimum_size = thumb_size


func _row(d) -> PanelContainer:
	var id: String = d.id
	var card := PanelKit.card()
	Tip.attach(card, Callable(self, "_tip").bind(id))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)

	var name_lbl := PanelKit.label("")   # 16 px title, wraps instead of clipping
	v.add_child(name_lbl)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var thumb := TextureRect.new()
	thumb.texture = Fx.tex("res://assets/rooms/%s.png" % id, ART)
	thumb.custom_minimum_size = THUMB_SMALL
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_child(thumb)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 2)
	top.add_child(mid)
	var sub := Label.new()
	sub.theme_type_variation = &"MicroDim"
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(sub)
	var bar := PanelKit.bar(PanelKit.TEAL)
	bar.custom_minimum_size = Vector2(0, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_child(bar)
	var gain := Label.new()
	gain.theme_type_variation = &"MicroLabel"
	gain.clip_text = true
	mid.add_child(gain)
	var buy := Button.new()
	var ready := StyleBoxFlat.new()
	ready.bg_color = PanelKit.col(9)
	ready.border_color = PanelKit.col(PanelKit.TEAL)
	ready.set_border_width_all(2)
	ready.set_content_margin_all(4)
	buy.add_theme_stylebox_override("normal", ready)
	buy.theme_type_variation = &"MicroButton"
	buy.icon = load(PanelKit.ICON % "cash")
	buy.expand_icon = true
	buy.add_theme_constant_override("icon_max_width", 16)
	buy.clip_text = true
	buy.custom_minimum_size = Vector2(BUY_W, 44)
	buy.add_theme_color_override("font_disabled_color", PanelKit.col(PanelKit.TEXT))
	buy.size_flags_horizontal = Control.SIZE_SHRINK_END
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.pressed.connect(_buy.bind(id, buy))
	top.add_child(buy)

	_rows[id] = {"gain": gain, "row": card, "thumb": thumb, "name": name_lbl, "sub": sub, "bar": bar, "buy": buy, "def": d}
	return card


## Tooltip for a producer row: output, share of production, next milestone, cost of the next 1 / 10 / max.
func _tip(id: String) -> String:
	var s: GameState = Game.state
	var d = Content.get_def("producers", id)
	var title := PanelText.title_of("producers", id)
	if not Sim.producer_available(s, id):
		return "%s\nLocked. Needs %s first." % [title, PanelText.title_of("producers", _order[maxi(_order.find(id) - 1, 0)])]
	var owned := s.owned(id)
	var mult := Rules.mult(s, "compute")
	var own_raw := Sim.producer_raw_rate(s, id)
	var total_raw := Sim.raw_rate(s)
	var share := 0.0 if own_raw.is_zero() or total_raw.is_zero() else pow(10.0, own_raw.log10() - total_raw.log10())
	var lines: Array[String] = []
	lines.append(title)
	lines.append("Base %s/s per unit, ×%d owned." % [BigNum.from_float(float(d.base_output)).format(), owned])
	lines.append("Output now %s/s (%.0f%% of raw production, total ×%.2f compute)." % [
		own_raw.mul_f(mult).format(), share * 100.0, mult])
	var next_ms := -1
	var doublings := 0
	for ms in Sim.MILESTONES:
		if owned >= ms:
			doublings += 1
		elif next_ms < 0:
			next_ms = ms
	if next_ms > 0:
		lines.append("Next ×2 output at %d owned (%d more). Doubles output per milestone." % [next_ms, next_ms - owned])
	else:
		lines.append("All milestones reached: ×%d output from them." % (1 << doublings))
	var k := Game.max_affordable(id)
	lines.append("Buy 1: %s · Buy 10: %s · Buy max (%d): %s" % [
		Game.producer_cost(id, 1).format(), Game.producer_cost(id, 10).format(), k,
		Game.producer_cost(id, maxi(k, 1)).format()])
	return "\n".join(lines)


## B hotkey: the next amount in the x1 / x10 / MAX row.
func cycle_amount() -> void:
	if _picker.visible:
		_picker.cycle()


## Amount this row's button buys right now (max → affordable count, may be 0).
func _count_for(id: String) -> int:
	if _picker.amount == AmountPicker.NEXT_MILESTONE:
		return Sim.to_milestone(Game.state.owned(id))
	return Game.max_affordable(id) if _picker.amount < 0 else _picker.amount


func _choose_focus(key: String) -> void:
	if Sim.choose_focus(Game.state, key):
		Game.save_now()
		_refresh()


func _refresh() -> void:
	var s: GameState = Game.state
	var mult := Rules.mult(s, "compute")
	var cash_rate := Sim.cash_per_second(s)
	var focus: String = s.run["layers"][2].get("focus", "")
	_picker.visible = s.owned(_order[0]) >= 5 or s.resets(1) > 0
	_focus_row.visible = s.resets(1) > 0 and focus == ""
	if _focus_row.visible:
		_guide.text = "Pick a bonus until Paradigm Shift"
	elif _picker.amount == AmountPicker.NEXT_MILESTONE:
		_guide.text = "2x buys to the next doubling"
	elif not (s.run["layers"][0]["training"] as Dictionary).is_empty():
		_guide.text = "Training in progress · Keep building"
	elif focus != "":
		_guide.text = "%s +%d%% until Paradigm Shift" % [focus.capitalize(), roundi((Sim.FOCUS[focus] - 1.0) * 100)]
	elif s.owned(_order[0]) == 0:
		_guide.text = "Buy a laptop to earn cash + compute"
	elif s.cur("compute").gte(BigNum.from_float(Sim.run_def(s, "fine_tune").min_compute)):
		_guide.text = "Try Fine-tune for a cash burst"
	else:
		_guide.text = "First run unlocks at 100 compute."
	# Tiers unlock in a chain, so the open tiers are a prefix of _order.
	var last_open := -1
	for i in _order.size():
		if Sim.producer_available(s, _order[i]):
			last_open = i
	_buyable = false
	for i in _order.size():
		var id: String = _order[i]
		var r: Dictionary = _rows[id]
		var d = r["def"]
		var shown := i <= last_open + 1
		(r["row"] as Control).visible = shown
		if not shown:
			continue
		var open := i <= last_open
		var owned := s.owned(id)
		(r["thumb"] as TextureRect).modulate = Color.WHITE if open else Fx.col(Fx.DISABLED)
		var buy := r["buy"] as Button
		var gain := r["gain"] as Label
		gain.visible = open
		if not open:
			(r["name"] as Label).text = str(d.title)
			(r["sub"] as Label).text = "Buy prior tier"
			(r["bar"] as ProgressBar).visible = false
			buy.text = "Locked"
			buy.disabled = true
			continue

		# Milestones: each one reached doubles this tier's output.
		var m := 1
		var next_ms := -1
		for ms in Sim.MILESTONES:
			if owned >= ms:
				m *= 2
			elif next_ms < 0:
				next_ms = ms
		(r["name"] as Label).text = str(d.title)
		var nxt := "×2 at %d" % next_ms if next_ms > 0 else "max ×%d" % m
		(r["sub"] as Label).text = "%d %s" % [owned, nxt]
		var bar := r["bar"] as ProgressBar
		bar.visible = next_ms > 0
		if next_ms > 0:
			var prev := 0
			for threshold in Sim.MILESTONES:
				if threshold < next_ms:
					prev = threshold
			bar.max_value = next_ms - prev
			bar.value = owned - prev

		var n := _count_for(id)
		if n == 0 and _picker.amount == AmountPicker.NEXT_MILESTONE:
			buy.disabled = true
			buy.text = "All boosts"
			gain.visible = false
			continue
		var shown_n := maxi(n, 1)
		var boost := next_ms > 0 and owned + shown_n >= next_ms
		gain.text = "+%s/s" % Sim.producer_gain(s, id, shown_n).mul_f(mult).format()
		gain.add_theme_color_override("font_color", PanelKit.col(PanelKit.GOLD if boost else PanelKit.CYAN))
		buy.add_theme_color_override("font_color", PanelKit.col(PanelKit.GOLD if boost else PanelKit.BRIGHT))
		var price := Game.producer_cost(id, shown_n)
		buy.disabled = n < 1 or s.cur("cash").lt(price)
		var action := "Buy %d" % shown_n if not buy.disabled else "x%d" % shown_n
		if buy.disabled and not cash_rate.is_zero():
			var wait := price.subtract(s.cur("cash")).divide(cash_rate).to_float()
			if wait < 360000:
				var eta := "%ds" % ceili(wait)
				if wait >= 60:
					eta = "%dm" % ceili(wait / 60.0)
				if wait >= 3600:
					eta = "%dh" % ceili(wait / 3600.0)
				action = "x%d ~%s" % [shown_n, eta]
		buy.text = "%s\n%s" % [action, price.format()]
		if not buy.disabled:
			_buyable = true
	_refresh_launches(s)
	_refresh_upgrades(s)


## Launch squares below the producers. Each shows once its conditions pass, with a cooldown bar and status.
func _build_launches(list: VBoxContainer) -> void:
	var box := PanelKit.section(list, "Launches", "breakthroughs")
	_launch_flow = HFlowContainer.new()
	_launch_flow.add_theme_constant_override("h_separation", 4)
	_launch_flow.add_theme_constant_override("v_separation", 4)
	box.add_child(_launch_flow)
	for d in Content.get_all("launches"):
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _square_box())
		card.custom_minimum_size.x = LAUNCH_W
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		card.add_child(v)
		var title := Label.new()
		title.theme_type_variation = &"MicroLabel"
		title.text = str(d.title)
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(title)
		var detail := PanelKit.label(str(d.description), PanelKit.CYAN)
		detail.theme_type_variation = &"MicroLabel"
		v.add_child(detail)
		var bar := PanelKit.bar(PanelKit.AMBER)
		bar.custom_minimum_size = Vector2(0, 6)
		bar.max_value = 1.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(bar)
		var status := Label.new()
		status.theme_type_variation = &"MicroDim"
		status.clip_text = true
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(status)
		# Flat button over the whole square takes the tap; the square itself draws the frame.
		var btn := Button.new()
		btn.flat = true
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.pressed.connect(_fire.bind(d.id))
		card.add_child(btn)
		Tip.attach(btn, Callable(self, "_launch_tip").bind(d.id))
		_launch_flow.add_child(card)
		_launches[d.id] = {"card": card, "btn": btn, "bar": bar, "status": status, "def": d}


func _square_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PanelKit.col(PanelKit.PANEL)
	sb.border_color = PanelKit.col(PanelKit.EDGE)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(2)
	return sb


func _refresh_launches(s: GameState) -> void:
	var any := false
	for id in _launches:
		var r: Dictionary = _launches[id]
		var d = r["def"]
		var shown := Rules.check_all(s, d.conditions)
		(r["card"] as Control).visible = shown
		if not shown:
			continue
		any = true
		var left := Launches.cooldown_left(s, id)
		var reason := Launches.blocker(s, id)
		(r["bar"] as ProgressBar).value = 1.0 - clampf(left / float(d.cooldown), 0.0, 1.0)  # fills as the cooldown runs out
		(r["status"] as Label).text = PanelKit.hms(left) if left > 0.0 else ("Ready" if reason == "" else "Locked")
		(r["btn"] as Button).disabled = reason != ""
	_launch_flow.get_parent().visible = any


func _fire(id: String) -> void:
	var r := Game.fire_launch(id)
	_report(r, "Launched %s." % str(Content.get_def("launches", id).title))
	_refresh()


## Exact numbers for a launch: effects, cost, cooldown, and time left.
func _launch_tip(id: String) -> String:
	var s: GameState = Game.state
	var d = Content.get_def("launches", id)
	var lines: Array[String] = [str(d.title)]
	for e in d.effects:
		if e.get("type", "") == "timed_mod":
			lines.append("Effect: %s x%.2f for %s." % [_key_label(str(e["key"])), float(e["value"]), PanelKit.hms(float(e["seconds"]))])
	lines.append("Cost: %s %s (%.0f%% of %s)." % [Launches.cost(s, id).format(), d.cost_currency,
		float(d.cost_share) * 100.0, d.cost_currency])
	lines.append("Cooldown: %s." % PanelKit.hms(float(d.cooldown) * Moonshots.cooldown_mult(s)))
	var left := Launches.cooldown_left(s, id)
	if left > 0.0:
		lines.append("Ready in %s." % PanelKit.hms(left))
	return "\n".join(lines)


func _key_label(key: String) -> String:
	match key:
		"cash":
			return "cash income"
		"compute":
			return "compute"
		"train_speed":
			return "training speed"
	return key


## Upgrades: one collapsed header with a count. Opening it lists the unlocked, unbought upgrades.
func _build_upgrades(list: VBoxContainer) -> void:
	_upgrade_head = PanelKit.button("", _toggle_upgrades)
	list.add_child(_upgrade_head)
	_upgrade_box = VBoxContainer.new()
	_upgrade_box.add_theme_constant_override("separation", 4)
	_upgrade_box.visible = false
	list.add_child(_upgrade_box)
	_upgrade_owned = Label.new()
	_upgrade_owned.theme_type_variation = &"MicroDim"
	_upgrade_box.add_child(_upgrade_owned)
	for d in Content.get_all("upgrades"):
		var b := Button.new()
		b.theme_type_variation = &"MicroButton"
		b.icon = load(PanelKit.ICON % "cash")
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 16)
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 44)
		b.text = "%s  %s" % [str(d.title), BigNum.from_float(float(d.cost)).format()]
		b.pressed.connect(_buy_upgrade.bind(d.id, b))
		Tip.attach(b, Callable(self, "_upgrade_tip").bind(d.id))
		_upgrade_box.add_child(b)
		_upgrades[d.id] = b
	_upgrade_hint = PanelKit.label("", PanelKit.DIM)
	_upgrade_box.add_child(_upgrade_hint)


func _toggle_upgrades() -> void:
	_upgrades_open = not _upgrades_open
	_upgrade_box.visible = _upgrades_open
	_refresh()


func _refresh_upgrades(s: GameState) -> void:
	var owned := Upgrades.owned_ids(s).size()
	_upgrade_owned.text = "%d owned of %d" % [owned, _upgrades.size()]
	var shown := 0
	for id in _upgrades:
		var b := _upgrades[id] as Button
		var reason := Upgrades.blocker(s, id)
		b.visible = not Upgrades.is_owned(s, id) and not reason.begins_with("locked")
		if not b.visible:
			continue
		shown += 1
		b.disabled = reason != ""
		if reason == "":
			_buyable = true
	_upgrade_head.visible = shown > 0 or owned > 0
	_upgrade_box.visible = _upgrade_head.visible and _upgrades_open
	var arrow := "-" if _upgrades_open else "+"
	_upgrade_head.text = "%s Upgrades (%d)" % [arrow, shown] if shown > 0 else "%s Upgrades (done)" % arrow if owned >= _upgrades.size() else "%s Upgrades (none)" % arrow
	_upgrade_hint.text = "All upgrades bought." if owned >= _upgrades.size() else "Next upgrades unlock as you grow."
	_upgrade_hint.visible = shown == 0


func _buy_upgrade(id: String, btn: Button) -> void:
	var r := Game.buy_upgrade(id)
	_report(r, "Bought %s." % str(Content.get_def("upgrades", id).title))
	if r.get("ok", false):
		Fx.pop(btn)
	_refresh()


## Exact effect of an upgrade (its own factor, or the synergy at the current owned count), cost and status.
func _upgrade_tip(id: String) -> String:
	var s: GameState = Game.state
	var d = Content.get_def("upgrades", id)
	var lines: Array[String] = [str(d.title), str(d.description)]
	var v := float(d.value)
	match str(d.kind):
		"double":
			lines.append("Effect: %s output x%.2f." % [PanelText.title_of("producers", d.target), 1.0 + v])
		"synergy":
			var now := minf(Upgrades.SYNERGY_CAP, v * s.owned(str(d.source)))
			lines.append("Effect: +%.0f%% %s output per %s owned, up to +%.0f%%. Now +%.0f%%." % [v * 100.0,
				PanelText.title_of("producers", d.target), PanelText.title_of("producers", d.source),
				Upgrades.SYNERGY_CAP * 100.0, now * 100.0])
		"cost":
			lines.append("Effect: %s costs -%.0f%%." % [PanelText.title_of("producers", d.target), v * 100.0])
		"revenue":
			lines.append("Effect: +%.0f%% cash from inference (compute to cash)." % (v * 100.0))
		"train_speed":
			lines.append("Effect: training runs take -%.0f%% seconds." % (v * 100.0))
	lines.append("Cost: %s cash." % BigNum.from_float(float(d.cost)).format())
	var reason := Upgrades.blocker(s, id)
	lines.append(reason if reason != "" else "Ready to buy.")
	return "\n".join(lines)


func _buy(id: String, btn: Button) -> void:
	var r := Game.buy_producer(id, _count_for(id))
	if not r.get("ok", false): Audio.play("cant_afford")
	var ok: bool = r.get("ok", false)
	var n: int = r.get("count", _picker.amount)
	var owned: int = Game.state.owned(id)
	var doubled := 1
	for ms in Sim.MILESTONES:
		if owned - n < ms and owned >= ms:
			doubled *= 2
	var message := "Bought %d %s" % [n, PanelText.title_of("producers", id)]
	if doubled > 1:
		message = "Milestone! %s x%d" % [PanelText.title_of("producers", id), doubled]
	_report(r, message)
	if ok:
		Fx.pop(btn)
	_refresh()


func _report(r: Dictionary, ok_text: String) -> void:
	var ok: bool = r.get("ok", false)
	_guide.visible = false
	_result.visible = true
	_result_timer.start(3.0)
	_result.text = ok_text if ok else str(r.get("reason", "Failed."))
	_result.add_theme_color_override("font_color", Fx.col(Fx.GREEN if ok else Fx.RED))


func is_unlocked() -> bool:
	return true


func wants_attention() -> bool:
	return _buyable
