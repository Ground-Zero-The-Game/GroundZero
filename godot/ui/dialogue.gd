extends CanvasLayer
# Small dialogue box for talking to a person: portrait, name, what they say, a trust meter and 2-3 plain choices (keys 1-3 or click, Esc leaves).
# Generic: `open({"name", "who" (Node3D for the portrait), "text", "trust", "trust_max", "choices": [{"id", "label", "tip", "enabled"}]}, on_choice)`.
# `on_choice(id)` runs when a choice is picked; call `update(spec)` to show the answer (new text, trust, choices) or `close()`.
# `open_survivor(recruit, survivor)` wires it to the RTS recruit code (rts/recruit.gd: talk / gift, rules.tres) so RTS only has to call that.
# Lives at main.dialogue_ui. The mouse is released while it is open.
const UITheme := preload("res://ui/theme.gd")
const Widgets := preload("res://ui/widgets.gd")
const Portrait := preload("res://ui/portrait.gd")
const W := 580
var _open := false
var _panel: PanelContainer
var _head: HBoxContainer
var _port: Control
var _name: Label
var _text: Label
var _trust: ProgressBar
var _trust_l: Label
var _row: VBoxContainer
var _hint: Label
var _cb: Callable
var _ids: Array[String] = []
var _enabled: Array[bool] = []
var _survivor: Node3D
var _recruit: Node

func is_open() -> bool: return _open

func _ready() -> void:
	layer = 14; process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Widgets.panel(Vector2(W, 0)); _panel.theme = UITheme.get_theme(); _panel.visible = false; add_child(_panel)
	var v := Widgets.vbox(); _panel.add_child(v)
	_head = HBoxContainer.new(); _head.add_theme_constant_override("separation", 16); v.add_child(_head)
	var col := Widgets.vbox(); col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _head.add_child(col)
	_name = Widgets.label("", UITheme.FS_TITLE, UITheme.C_ACCENT); col.add_child(_name)
	_text = Widgets.label("", UITheme.FS); _text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _text.custom_minimum_size = Vector2(W - 190, 0); col.add_child(_text)
	var tr := HBoxContainer.new(); tr.add_theme_constant_override("separation", 10); v.add_child(tr)
	tr.add_child(Widgets.label("Trust", UITheme.FS_SMALL, UITheme.C_MUTED))
	_trust = Widgets.progress(UITheme.good(), Vector2(260, 12)); _trust.size_flags_vertical = Control.SIZE_SHRINK_CENTER; tr.add_child(_trust)
	_trust_l = Widgets.label("", UITheme.FS_SMALL, UITheme.C_MUTED); tr.add_child(_trust_l)
	_row = Widgets.vbox(); v.add_child(_row)
	_hint = Widgets.label("", UITheme.FS_SMALL, UITheme.C_MUTED); v.add_child(_hint)
	_panel.resized.connect(_place); get_viewport().size_changed.connect(_place)

func _place() -> void:
	var vs := Vector2(get_viewport().get_visible_rect().size)
	_panel.position = Vector2(40.0, vs.y - _panel.size.y - 100.0).round()      # bottom-left: the speaker stays visible in the middle of the screen

func open(spec: Dictionary, on_choice: Callable) -> void:
	_cb = on_choice; _open = true
	if _port != null: _port.queue_free(); _port = null
	var who := spec.get("who") as Node3D
	if who != null and is_instance_valid(who) and DisplayServer.get_name() != "headless":
		_port = Portrait.make(who, 120); _head.add_child(_port); _head.move_child(_port, 0)
	_panel.visible = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	update(spec); _place()

func update(spec: Dictionary) -> void:
	_name.text = spec.get("name", "") as String
	_text.text = spec.get("text", "") as String
	var tmax := float(spec.get("trust_max", 0.0))
	_trust.get_parent().visible = tmax > 0.0
	if tmax > 0.0: _trust.max_value = tmax; _trust.value = float(spec.get("trust", 0.0)); _trust_l.text = "%d / %d" % [int(float(spec.get("trust", 0.0))), int(tmax)]
	for c in _row.get_children(): _row.remove_child(c); c.queue_free()      # remove now (not just queue_free): otherwise old and new buttons both count and the box grows each time
	_ids.clear(); _enabled.clear()
	var i := 0
	for ch: Dictionary in (spec.get("choices", []) as Array):
		i += 1
		var id := ch.get("id", "") as String; var on := bool(ch.get("enabled", true))
		var b := Widgets.button("%d   %s%s" % [i, ch.get("label", ""), ch.get("reason", "")], func() -> void: _pick(id), ch.get("tip", "") as String)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.disabled = not on; _row.add_child(b)
		_ids.append(id); _enabled.append(on)
	_hint.text = "1 or click to continue.   Esc to walk away." if i == 1 else "1-%d or click to choose.   Esc to walk away." % i
	_panel.reset_size(); _place.call_deferred()

func close() -> void:
	if not _open: return
	_open = false; _panel.visible = false; _survivor = null; _recruit = null
	if not get_tree().paused and not (get_parent().get("rts") as bool): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _pick(id: String) -> void:
	if _cb.is_valid(): _cb.call(id)

func _unhandled_input(e: InputEvent) -> void:
	if not _open or not (e is InputEventKey) or not (e as InputEventKey).pressed or (e as InputEventKey).echo: return
	var k := (e as InputEventKey).keycode
	if k == KEY_ESCAPE: close(); get_viewport().set_input_as_handled(); return
	var n := int(k) - int(KEY_1)
	if n >= 0 and n < _ids.size() and _enabled[n]: _pick(_ids[n]); get_viewport().set_input_as_handled()

# --- the recruit conversation (rts/recruit.gd) ---------------------------------------------------------
func open_survivor(recruit: Node, s: Node3D) -> void:
	_recruit = recruit; _survivor = s
	open(_survivor_spec(s, "Who are you? What do you want?"), _survivor_choice)

func _survivor_spec(s: Node3D, line: String) -> Dictionary:
	var rules: Resource = _recruit.get("rules") as Resource
	var need := "%s x%d" % [rules.get("need_item"), rules.get("need_count")]
	var inv: Object = get_parent().get("player_inv")
	var have: bool = inv != null and (inv.call("count", rules.get("need_item")) as int) >= (rules.get("need_count") as int)
	var gifted := bool(s.get("gifted"))
	return {"name": s.get("survivor_name"), "who": s, "text": line, "trust": s.get("trust"), "trust_max": rules.get("trust_to_join"),
		"choices": [
			{"id": "join", "label": "Join me. It's safer together.", "tip": "A talk: trust goes up, then they need time before the next one"},
			{"id": "trade", "label": ("Here, take %s." % need) if not gifted else "(They already have what they need from you)", "enabled": have and not gifted, "reason": "" if (have or gifted) else "  (you need %s)" % need, "tip": "A gift earns a lot of trust" + ("" if have else "; you don't have %s" % need)},
			{"id": "leave", "label": "Leave them be."}]}

func _survivor_choice(id: String) -> void:
	if id == "leave" or _survivor == null or not is_instance_valid(_survivor): close(); return
	var s := _survivor
	var msg := (_recruit.call("talk", s) if id == "join" else _recruit.call("gift", s)) as String
	if not is_instance_valid(s) or s.is_queued_for_deletion(): var full := float((_recruit.get("rules") as Resource).get("trust_to_join")); update({"name": msg.get_slice(" ", 0), "text": "%s joins your squad." % msg.get_slice(" ", 0), "trust": full, "trust_max": full, "choices": [{"id": "leave", "label": "Let's go."}]}); _survivor = null; return
	update(_survivor_spec(s, msg))
