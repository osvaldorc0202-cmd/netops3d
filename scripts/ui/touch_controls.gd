class_name TouchControls
extends CanvasLayer
## Controles táctiles: joystick flotante (mitad izquierda), deslizar para mirar (resto) y botones.

signal move_changed(v: Vector2)
signal look_delta(d: Vector2)
signal action_pressed
signal drop_pressed

const JOY_R := 100.0
var _joy_id := -1
var _look_id := -1
var _origin := Vector2.ZERO
var _base: Panel
var _knob: Panel
var _buttons: Array[Control] = []

static func is_needed() -> bool:
    return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

func _ready() -> void:
    layer = 5
    var root := Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    _base = _circle(JOY_R * 2.0, Color(1, 1, 1, 0.12))
    _knob = _circle(JOY_R * 0.8, Color(1, 1, 1, 0.35))
    _base.visible = false
    _knob.visible = false
    root.add_child(_base)
    root.add_child(_knob)
    _add_button(root, "Usar", Vector2(-190, -270), Vector2(150, 150), func(): action_pressed.emit())
    _add_button(root, "Soltar", Vector2(-190, -100), Vector2(150, 70), func(): drop_pressed.emit())

func _circle(d: float, color: Color) -> Panel:
    var p := Panel.new()
    p.size = Vector2(d, d)
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var sb := StyleBoxFlat.new()
    sb.bg_color = color
    sb.set_corner_radius_all(int(d / 2.0))
    p.add_theme_stylebox_override("panel", sb)
    return p

func _add_button(root: Control, text: String, offs: Vector2, sz: Vector2, cb: Callable) -> void:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", 24)
    b.anchor_left = 1.0
    b.anchor_right = 1.0
    b.anchor_top = 1.0
    b.anchor_bottom = 1.0
    b.offset_left = offs.x
    b.offset_top = offs.y
    b.offset_right = offs.x + sz.x
    b.offset_bottom = offs.y + sz.y
    b.button_down.connect(cb)
    root.add_child(b)
    _buttons.append(b)

func _over_button(pos: Vector2) -> bool:
    for b in _buttons:
        if b.get_global_rect().has_point(pos):
            return true
    return false

func set_active(on: bool) -> void:
    visible = on
    if not on:
        _release_joy()
        _look_id = -1

func _release_joy() -> void:
    _joy_id = -1
    _base.visible = false
    _knob.visible = false
    move_changed.emit(Vector2.ZERO)

func _input(event: InputEvent) -> void:
    if not visible:
        return
    if event is InputEventScreenTouch:
        var pos: Vector2 = event.position
        if event.pressed:
            if _over_button(pos):
                return
            if pos.x < get_viewport().get_visible_rect().size.x * 0.4 and _joy_id == -1:
                _joy_id = event.index
                _origin = pos
                _base.position = pos - _base.size * 0.5
                _knob.position = pos - _knob.size * 0.5
                _base.visible = true
                _knob.visible = true
            elif _look_id == -1:
                _look_id = event.index
        elif event.index == _joy_id:
            _release_joy()
        elif event.index == _look_id:
            _look_id = -1
    elif event is InputEventScreenDrag:
        if event.index == _joy_id:
            var d: Vector2 = (event.position - _origin).limit_length(JOY_R)
            _knob.position = _origin + d - _knob.size * 0.5
            move_changed.emit(d / JOY_R)
        elif event.index == _look_id:
            look_delta.emit(event.relative)
