class_name Player
extends CharacterBody3D
## Jugador en primera persona: caminar, mirar, apuntar (rayo desde la cámara) y usar.
## Inventario de 1 slot: `held` = "", "switch", "server" o "cable".

signal prompt_changed(text: String)
signal held_changed(kind: String)
signal toast_requested(text: String)

const SPEED := 3.2
const MOUSE_SENS := 0.0025
const TOUCH_SENS := 0.006

var held: String = "":
    set(value):
        held = value
        held_changed.emit(value)
var cable_from: Port3D = null
var controls_enabled := true
var terminal: TerminalUI

var _cam: Camera3D
var _ray: RayCast3D
var _pitch := 0.0
var _touch_move := Vector2.ZERO
var _last_prompt := "\u0000"

func _ready() -> void:
    collision_layer = 0
    collision_mask = 1 | 4            # mundo + barreras solo para el jugador
    var cs := CollisionShape3D.new()
    var cap := CapsuleShape3D.new()
    cap.radius = 0.3
    cap.height = 1.7
    cs.shape = cap
    cs.position.y = 0.85
    add_child(cs)
    _cam = Camera3D.new()
    _cam.position = Vector3(0, 1.6, 0)
    _cam.fov = 75
    _cam.near = 0.05
    add_child(_cam)
    _ray = RayCast3D.new()             # el "dedo" del jugador: 3 m hacia donde mira
    _ray.target_position = Vector3(0, 0, -3)
    _ray.collision_mask = 1 | 2        # ve el mundo (paredes) y los interactuables
    _cam.add_child(_ray)
    _key("mv_fwd", KEY_W)
    _key("mv_back", KEY_S)
    _key("mv_left", KEY_A)
    _key("mv_right", KEY_D)
    _key("use", KEY_E)
    _key("drop", KEY_Q)

func _key(action: StringName, key: Key) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)
    var ev := InputEventKey.new()
    ev.physical_keycode = key
    InputMap.action_add_event(action, ev)

# ---- entradas desde los controles táctiles ----
func set_move(v: Vector2) -> void:
    _touch_move = v

func look_touch(d: Vector2) -> void:
    if controls_enabled:
        _look(d * TOUCH_SENS)

func _look(d: Vector2) -> void:
    rotate_y(-d.x)
    _pitch = clampf(_pitch - d.y, -1.4, 1.4)
    _cam.rotation.x = _pitch

func _unhandled_input(e: InputEvent) -> void:
    if not controls_enabled:
        return
    if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        _look(e.relative * MOUSE_SENS)
    elif e is InputEventMouseButton and e.pressed and not TouchControls.is_needed():
        Input.mouse_mode = Input.MOUSE_MODE_CAPTURED    # clic = capturar el mouse (PC)
    elif e.is_action_pressed("ui_cancel"):
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    elif e.is_action_pressed("use"):
        use()
    elif e.is_action_pressed("drop"):
        drop()

func _physics_process(delta: float) -> void:
    var v := Vector2.ZERO
    if controls_enabled:
        v = Input.get_vector("mv_left", "mv_right", "mv_fwd", "mv_back")
        if v == Vector2.ZERO:
            v = _touch_move
    var dir := global_transform.basis * Vector3(v.x, 0, v.y)
    velocity.x = dir.x * SPEED
    velocity.z = dir.z * SPEED
    velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
    move_and_slide()
    _update_prompt()

func _target() -> Interactable:
    var c := _ray.get_collider()
    return c as Interactable

func _update_prompt() -> void:
    var t: Interactable = _target() if controls_enabled else null
    var text: String = t.get_prompt(self) if t != null else ""
    if text != _last_prompt:
        _last_prompt = text
        prompt_changed.emit(text)

func use() -> void:
    if not controls_enabled:
        return
    var t := _target()
    if t != null:
        t.interact(self)
    else:
        toast("Acércate y apunta a un objeto.")

func drop() -> void:
    if held != "":
        held = ""
        cable_from = null
        toast("Soltaste el objeto.")

func toast(text: String) -> void:
    toast_requested.emit(text)

func open_terminal(dev: NetDevice) -> void:
    if terminal != null:
        terminal.open(dev)
