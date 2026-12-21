extends SceneTree
## Exercise the actual purchase buttons, including a reset and a saved lab focus.
## Run with godot --headless -s tools/lab_smoke.gd

const SAVE := "user://lab_smoke.json"


func _initialize() -> void:
	await process_frame
	var game = root.get_node("Game")
	var saves = root.get_node("SaveSystem")
	game.save_path = SAVE
	saves.delete(SAVE)
	game.state.persist["intro_seen"] = true
	change_scene_to_file("res://src/ui/main.tscn")
	await scene_changed
	game.running = false
	var panel = current_scene.get("_panels")["producers"]
	var id: String = panel._order[0]
	var button: Button = panel._rows[id]["buy"]
	var s: GameState = game.state
	if panel._picker.visible or panel._result.visible or not panel._guide.visible:
		return _fail("opening should show just the buying guide")
	var panels: Dictionary = current_scene.get("_panels")
	var training = panels["training"]
	s.set_cur("compute", BigNum.from_float(100))
	training._refresh()
	if training._cards.fine_tune.btn.disabled or not training._cards.standard.btn.disabled or not training._cards.frontier.btn.disabled:
		return _fail("Fine-tune should be the only starter run")
	button.pressed.emit()
	if s.owned(id) != 1:
		return _fail("starter purchase")
	var rail = current_scene.find_children("*", "GoalRail", true, false)[0]
	var next := {"kind": "producer", "id": "cloud_gpus"}
	var fraction := s.cur("cash").to_float() / Sim.cost_for(s, next.id, 1).to_float()
	if not is_equal_approx(rail._display_progress(next), fraction):
		return _fail("purchase goal must show the actual fraction of the price")
	s.set_cur("cash", Sim.cost_for(s, id, 24))
	for i in 4:
		button.pressed.emit()
	if not panel._picker.visible:
		return _fail("bulk buying after five laptops")
	s.set_cur("cash", Sim.cost_for(s, id, 20))
	panel._picker.select(AmountPicker.NEXT_MILESTONE)
	if button.disabled:
		return _fail("milestone affordability")
	button.pressed.emit()
	if s.owned(id) != 25 or not s.cur("cash").is_zero():
		return _fail("milestone purchase")
	s.run["layers"][1]["life"] = BigNum.from_float(1e8)
	panels.funding._refresh()
	if panels.funding._staff_section.visible:
		return _fail("staff shown before funding")
	if not game.reset_layer(1)["ok"]:
		return _fail("funding reset")
	if panel._picker.amount != 1 or button.disabled:
		return _fail("starter purchase after funding")
	panels.funding._refresh()
	panels.generation._refresh()
	if not panels.funding._staff_section.visible or panels.generation._desk.visible:
		return _fail("funding should unlock staff only")
	s.set_cur("compute", BigNum.from_float(1000))
	training._refresh()
	if not training._batch.visible or training._batch.disabled:
		return _fail("funding should unlock manual batches")
	training._batch.pressed.emit()
	if s.run.layers[0].training.get("queued", 0) != Sim.BATCH_SIZE - 1:
		return _fail("batch button did not queue repeats")
	training._batch.pressed.emit()
	if s.run.layers[0].training.has("queued") or s.run.layers[0].training.is_empty():
		return _fail("stopping a batch should preserve the active run")
	s.persist["lifetime_resets"][1] = 1
	panels.generation._refresh()
	if not panels.generation._desk.visible or panels.generation._slider.get_parent().visible:
		return _fail("returning players keep their desk before shipping again")
	panel._focus_row.get_child(0).pressed.emit()
	var restored := GameState.from_dict(s.db, saves.load_data(SAVE))
	saves.delete(SAVE)
	if restored.run["layers"][2].get("focus", "") != "cash":
		return _fail("save and restore focus")
	current_scene.call("_select", "benchmarks")
	var badges = current_scene.get("_panels")["benchmarks"]
	badges._select("Sets")
	var set_id := "beacon_ember"
	var row: Dictionary = badges._rows[set_id]
	if not row.card.visible or not row.pin.visible:
		return _fail("beacon set missing")
	row.pin.pressed.emit()
	restored = GameState.from_dict(s.db, saves.load_data(SAVE))
	saves.delete(SAVE)
	if Rules.next_goals(restored, 1)[0].id != set_id:
		return _fail("pinned set did not survive saving")
	s.run["layers"][0]["owned"][id] = 5
	s.run["layers"][2]["best"] = 4.0
	s.set_cur("compute", BigNum.from_float(1000))
	Sim.tick(s, 0.0)
	badges._select("Earned")
	if not row.card.visible or row.pin.visible or not row.reward.visible or s.persist["tracked_benchmark"] != "":
		return _fail("earned set did not replace the pin with a reward")
	print("LAB OK")
	quit()


func _fail(reason: String) -> void:
	printerr("FAIL ", reason)
	quit(1)
