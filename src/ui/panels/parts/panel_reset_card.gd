class_name PanelResetCard
extends PanelContainer
## One layer reset: what it yields, what it keeps and wipes, and a confirm step before it runs.

const PURPOSE := ["", "Hire staff and choose a free lab focus.", "Fund research and set alignment.",
	"Automate your lab and start the AGI race.", "Buy permanent perks and enter challenges."]
const WIPES := {
	1: "Restart equipment, cash, compute and active training. Keep staff, equity, focus and best score.",
	2: "Restart equipment, cash, compute, training, equity and staff. Keep research, focus and best score.",
	3: "Restart the lab, staff, equity, insights, research, focus and generation score. Keep breakthroughs, data, energy and automation.",
	4: "Restart the lab, staff, research, focus, generation score, data, energy and paradigm upgrades. Keep breakthroughs, automation, moonshots, legacy, AGI progress, rivals and challenges.",
}
const LAYER_ART := ["", "funding", "generation", "paradigm", "singularity"]

var layer: int = 0
var _on_result: Callable
var _gain: Label
var _holding: Label
var _eta: Label
var _why: Label
var _button: Button
var _dialog: ConfirmationDialog


## Preview the next reset only after its prerequisite.
static func is_layer_unlocked(k: int) -> bool:
	var s: GameState = _game().state
	return s.resets(k) > 0 or (s.resets(k - 1) > 0 if k > 1 else Sim.reset_preview(s, 1)["allowed"])


static func _game() -> Node:
	var loop := Engine.get_main_loop()
	return loop.root.get_node_or_null("Game") if loop is SceneTree else null


## Builds the card for layer k. `on_result` receives (sim_result, ok_text) after the reset runs.
func setup(k: int, on_result: Callable) -> PanelResetCard:
	layer = k
	_on_result = on_result
	PanelKit.style_card(self)
	Tip.attach(self, Callable(self, "_tip"))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.add_child(PanelKit.icon(LAYER_ART[k], 1.5, PanelKit.LEGACY))
	head.add_child(PanelKit.label(PanelText.layer_title(k), PanelKit.BRIGHT))
	head.add_child(PanelHelp.button(LAYER_ART[k]))
	v.add_child(head)
	_gain = PanelKit.label("", PanelKit.GOLD)
	_holding = PanelKit.label("", PanelKit.TEXT)
	_eta = PanelKit.label("", PanelKit.MUTED, true)  # micro font: the estimate stays on one line at 360 px, see _eta_text
	_eta.theme_type_variation = &"MicroDim"
	v.add_child(_gain)
	v.add_child(_holding)
	v.add_child(_eta)
	v.add_child(PanelKit.caption(WIPES[k]))
	_why = PanelKit.caption()
	v.add_child(_why)
	_button = PanelKit.button("", Callable(), false)
	_button.theme_type_variation = &"MicroButton"   # 8 px: "Run +N Breakthroughs" fits the card width
	_button.pressed.connect(_confirm_dialog)
	v.add_child(_button)
	_dialog = ConfirmationDialog.new()
	_dialog.exclusive = false   # several panels live in one window in the dev harness; only one dialog opens at a time anyway
	_dialog.confirmed.connect(_do_reset)
	_dialog.get_label().theme_type_variation = &"MicroLabel"
	_dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog.get_label().custom_minimum_size.y = 72
	_dialog.get_ok_button().custom_minimum_size.y = 40
	_dialog.get_cancel_button().custom_minimum_size.y = 40
	add_child(_dialog)
	refresh()
	return self


func refresh() -> void:
	var p: Dictionary = Sim.reset_preview(_game().state, layer)
	var cur: String = PanelText.cur_name(str(p["currency"]))
	var gain := int(p["gain"])
	_gain.text = PURPOSE[layer]
	_holding.text = "You hold: %s %s" % [(p["holding"] as BigNum).format(), cur]
	_eta.text = _eta_text(Rules.reset_eta(_game().state, layer))
	var allowed: bool = p["allowed"]
	if not allowed:
		_why.text = "Earn more cash to unlock this reset." if gain == 0 else str(p["reason"])
	elif p["highlight"]:
		_why.text = "Recommended gain reached."
	else:
		_why.text = ""
	_button.text = "Reset for +%d %s" % [gain, cur]   # the full name is in the dialog and the header
	_button.disabled = not allowed
	_dialog.title = "Run %s?" % PanelText.layer_title(layer)
	_dialog.dialog_text = "You gain +%d %s. %s" % [gain, cur, WIPES[layer]]


## Full explanation of this reset: gain, holding, what it wipes, and why it is or isn't allowed now.
func _tip() -> String:
	var p: Dictionary = Sim.reset_preview(_game().state, layer)
	var cur: String = PanelText.cur_name(str(p["currency"]))
	var lines: Array[String] = [
		"Run %s" % PanelText.layer_title(layer),
		"Gain on reset: +%d %s. You hold %s." % [int(p["gain"]), cur, (p["holding"] as BigNum).format()],
		WIPES[layer],
	]
	if not p["allowed"]:
		lines.append(str(p["reason"]))
	elif p["highlight"]:
		lines.append("Recommended gain reached.")
	lines.append("Est.: times assume cash income stays at today's rate.")
	return "\n".join(lines)


## "Worth it ~12m | +1 ~3m" (at the current cash rate; short so it stays on one line at 360 px). "now" once worth it;
## "-" when there is no income.
func _eta_text(e: Dictionary) -> String:
	var worth := "now" if e["worth_now"] else _dur(float(e["worth_in"]))
	return "Worth it %s | +1 %s" % [worth, _dur(float(e["next_in"]))]


## "~12m" style, "<1m" under a minute, "-" when the rate is zero (INF).
static func _dur(sec: float) -> String:
	if is_inf(sec):
		return "-"
	return "<1m" if sec < 60.0 else "~" + _span(sec)


## Coarse time: "<1m", "12m", "3h", "5d", "over 100y".
static func _span(sec: float) -> String:
	if sec >= 3.15e9:
		return "over 100y"
	if sec < 60.0:
		return "<1m"
	if sec < 3600.0:
		return "%dm" % roundi(sec / 60.0)
	if sec < 86400.0:
		return "%dh" % roundi(sec / 3600.0)
	return "%dd" % roundi(sec / 86400.0)


func _do_reset() -> void:
	var r: Dictionary = _game().reset_layer(layer)
	_on_result.call(r, "%s done." % PanelText.layer_title(layer))


func _confirm_dialog() -> void:
	var vp := get_viewport_rect().size
	_dialog.popup_centered(Vector2i(roundi(minf(480.0, vp.x - 16.0)), roundi(minf(240.0, vp.y - 16.0))))
