extends Node3D
## Escena principal. Construye sala, rack, cajas, jugador y UI por código
## (así el proyecto no depende de editar .tscn a mano y es fácil de leer).

const SPONSOR_URL := "https://github.com/sponsors/osvaldorc0202-cmd"
const BITCOIN_ADDRESS := "bc1qn6f9wrwk4qx5tacxud2wwrf0zwff39mqlhkyur"

var player: Player
var rack: Rack
var term: TerminalUI
var touch: TouchControls
var _prompt: Label
var _held: Label
var _toast: Label
var _goals: Label
var _status: Label
var _won := false
var _toast_time := 0.0

func _ready() -> void:
    _build_environment()
    _build_room()
    rack = Rack.new()
    rack.position = Vector3(0, 0, -3)
    add_child(rack)
    _build_crates()
    _build_player()
    _build_ui()
    NetSim.links_changed.connect(_refresh_goals)
    NetSim.ping_succeeded.connect(_refresh_goals)
    NetSim.env_changed.connect(_on_env)
    NetSim.event.connect(func(t: String): _show_toast(t, 5.0))
    _refresh_goals()
    _show_toast("Fase 2: instala un SAI, un switch y un servidor; dales corriente y red.", 7.0)

func _build_environment() -> void:
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.05, 0.06, 0.09)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.75, 0.8, 0.9)
    env.ambient_light_energy = 0.6
    var we := WorldEnvironment.new()
    we.environment = env
    add_child(we)
    for pos in [Vector3(-2, 2.8, -1), Vector3(2, 2.8, -1), Vector3(0, 2.8, 2)]:
        var l := OmniLight3D.new()    # sin sombras: barato en móviles
        l.position = pos
        l.omni_range = 7.0
        l.light_energy = 1.0
        add_child(l)

func _build_room() -> void:
    _static_box(Vector3(8, 0.2, 8), Vector3(0, -0.1, 0), Color(0.16, 0.18, 0.24))        # suelo
    _static_box(Vector3(8, 3, 0.2), Vector3(0, 1.5, -4.1), Color(0.3, 0.34, 0.44))        # fondo
    _static_box(Vector3(8, 3, 0.2), Vector3(0, 1.5, 4.1), Color(0.3, 0.34, 0.44))
    _static_box(Vector3(0.2, 3, 8), Vector3(-4.1, 1.5, 0), Color(0.3, 0.34, 0.44))
    _static_box(Vector3(0.2, 3, 8), Vector3(4.1, 1.5, 0), Color(0.3, 0.34, 0.44))

func _static_box(size: Vector3, pos: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.collision_layer = 1
    body.position = pos
    add_child(body)
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    cs.shape = bs
    body.add_child(cs)
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    mi.material_override = m
    body.add_child(mi)

func _build_crates() -> void:
    var defs := [["ups", Color(0.6, 0.35, 0.1)], ["switch", Color(0.2, 0.55, 0.45)], ["server", Color(0.3, 0.35, 0.55)],
        ["pcable", Color(0.9, 0.55, 0.1)], ["cable", Color(0.2, 0.45, 0.8)], ["ac", Color(0.8, 0.85, 0.9)]]
    for i in defs.size():
        var c := Crate.new()
        c.setup(defs[i][0], defs[i][1])
        c.position = Vector3(-3.3, 0.3, -3.0 + i * 1.2)
        add_child(c)
    var ac := ACSpot.new()
    ac.setup()
    ac.position = Vector3(3.0, 2.3, -3.85)    # pared del fondo, a la derecha
    add_child(ac)

func _build_player() -> void:
    player = Player.new()
    player.position = Vector3(0, 0.05, 1.5)
    add_child(player)

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var root := Control.new()
    root.set_anchors_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(root)
    var cross := _label(root, "+", 30)
    cross.set_anchors_preset(Control.PRESET_CENTER)
    cross.grow_horizontal = Control.GROW_DIRECTION_BOTH
    cross.grow_vertical = Control.GROW_DIRECTION_BOTH
    _prompt = _label(root, "", 22)
    _prompt.anchor_right = 1.0
    _prompt.anchor_top = 0.55
    _prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _toast = _label(root, "", 20)
    _toast.anchor_right = 1.0
    _toast.anchor_top = 0.04
    _toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _held = _label(root, "Mano: vacía", 18)
    _held.position = Vector2(16, 12)
    _status = _label(root, "", 14)
    _status.position = Vector2(16, 40)
    _goals = _label(root, "", 16)
    _goals.anchor_left = 1.0
    _goals.anchor_right = 1.0
    _goals.offset_left = -430
    _goals.offset_right = -12
    _goals.offset_top = 12
    _goals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var support_button := Button.new()
    support_button.text = "Apoyar proyecto"
    support_button.tooltip_text = "Donación opcional mediante GitHub Sponsors"
    support_button.anchor_left = 0.5
    support_button.anchor_right = 0.5
    support_button.anchor_top = 1.0
    support_button.anchor_bottom = 1.0
    support_button.offset_left = -172
    support_button.offset_top = -64
    support_button.offset_right = -4
    support_button.offset_bottom = -16
    support_button.pressed.connect(_open_sponsor_page)
    root.add_child(support_button)
    var bitcoin_button := Button.new()
    bitcoin_button.text = "Donar BTC"
    bitcoin_button.tooltip_text = "Copia la dirección Bitcoin para recibir una donación"
    bitcoin_button.anchor_left = 0.5
    bitcoin_button.anchor_right = 0.5
    bitcoin_button.anchor_top = 1.0
    bitcoin_button.anchor_bottom = 1.0
    bitcoin_button.offset_left = 4
    bitcoin_button.offset_top = -64
    bitcoin_button.offset_right = 172
    bitcoin_button.offset_bottom = -16
    bitcoin_button.pressed.connect(_copy_bitcoin_address)
    root.add_child(bitcoin_button)
    # Terminal y controles táctiles
    term = TerminalUI.new()
    add_child(term)
    player.terminal = term
    touch = TouchControls.new()
    add_child(touch)
    touch.set_active(TouchControls.is_needed())
    touch.move_changed.connect(player.set_move)
    touch.look_delta.connect(player.look_touch)
    touch.action_pressed.connect(player.use)
    touch.drop_pressed.connect(player.drop)
    term.opened.connect(_on_term_opened)
    term.closed.connect(_on_term_closed)
    player.prompt_changed.connect(func(t: String): _prompt.text = t)
    player.toast_requested.connect(func(t: String): _show_toast(t, 4.0))
    player.held_changed.connect(_on_held_changed)

func _open_sponsor_page() -> void:
    var error := OS.shell_open(SPONSOR_URL)
    if error != OK:
        push_error("No se pudo abrir la página de GitHub Sponsors: %s" % error_string(error))

func _copy_bitcoin_address() -> void:
    DisplayServer.clipboard_set(BITCOIN_ADDRESS)
    _show_toast("Dirección BTC copiada. Envía solo Bitcoin por la red Bitcoin.", 6.0)

func _on_term_opened() -> void:
    player.controls_enabled = false
    touch.set_active(false)

func _on_term_closed() -> void:
    player.controls_enabled = true
    touch.set_active(TouchControls.is_needed())

func _label(parent: Control, text: String, size: int) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_constant_override("outline_size", 6)
    l.add_theme_color_override("font_outline_color", Color.BLACK)
    parent.add_child(l)
    return l

func _on_held_changed(kind: String) -> void:
    _held.text = "Mano: %s" % (Crate.NAMES[kind] if kind != "" else "vacía")
    rack.set_ghosts(NetDevice.size_u(kind) > 0)   # muestra las ranuras verdes

func _show_toast(t: String, secs: float) -> void:
    _toast.text = t
    _toast_time = secs

func _process(delta: float) -> void:
    if _toast_time > 0.0:
        _toast_time -= delta
        if _toast_time <= 0.0:
            _toast.text = ""

func _mark(b: bool) -> String:
    return "[x]" if b else "[ ]"

func _on_env() -> void:
    var t := "Ambiente: %d °C%s" % [roundi(NetSim.ambient()), "  (aire acond. activo)" if NetSim.ac_on else ""]
    for d in NetSim.devices:
        if d.kind == "ups":
            t += "\n%s  %d/%d W%s" % [d.hostname, d.load_w, d.capacity, "  ¡SOBRECARGA!" if d.overloaded else ""]
        else:
            t += "\n%s  %s  %d °C%s" % [d.hostname, "ON" if d.powered else "OFF", roundi(d.temp), "  ⚠" if d.temp >= 70.0 else ""]
    _status.text = t
    _refresh_goals()

func _refresh_goals() -> void:
    var ups := false
    var others := 0
    var all_on := true
    for d in NetSim.devices:
        if d.kind == "ups":
            ups = true
        else:
            others += 1
            if not d.powered:
                all_on = false
    var g1 := ups and others >= 2
    var g2 := g1 and all_on
    var g4 := NetSim.ac_on
    _goals.text = "Objetivos (Fase 2)\n%s SAI, switch y servidor en el rack\n%s Cable de corriente (naranja) del SAI a cada equipo\n%s Cable de red, IPs y ping entre servidor y switch\n%s Instala el aire acondicionado y no pases de 85 °C" % [_mark(g1), _mark(g2), _mark(NetSim.ping_ok), _mark(g4)]
    if g1 and g2 and NetSim.ping_ok and g4 and not _won:
        _won = true
        _show_toast("¡Fase 2 completada! Energía, red y refrigeración funcionan.", 8.0)
