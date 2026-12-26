class_name Rack
extends Node3D
## Rack de 19" a escala de juego (x2). 15U de alto. Gestiona ranuras y montaje de equipos.

const U := 0.12
const U_COUNT := 15
const WIDTH := 1.0
const DEPTH := 0.9
const BASE := 0.05

var slots: Array[RackSlot] = []
var ghosts_on := false

func _ready() -> void:
    var steel := Color(0.12, 0.13, 0.16)
    var h := BASE + U * U_COUNT
    # Estructura (capa 1 = mundo). El frente queda abierto para que el rayo llegue a los equipos.
    _box(Vector3(0.04, h, DEPTH), Vector3(-WIDTH * 0.5 - 0.02, h * 0.5, 0), steel, 1)
    _box(Vector3(0.04, h, DEPTH), Vector3(WIDTH * 0.5 + 0.02, h * 0.5, 0), steel, 1)
    _box(Vector3(WIDTH + 0.08, h, 0.04), Vector3(0, h * 0.5, -DEPTH * 0.5), steel, 1)
    _box(Vector3(WIDTH + 0.08, 0.04, DEPTH), Vector3(0, h + 0.02, 0), steel, 1)
    _box(Vector3(WIDTH + 0.08, BASE, DEPTH), Vector3(0, BASE * 0.5, 0), steel, 1)
    # Barrera invisible solo para el jugador (capa 4): no deja entrar al rack pero no bloquea el rayo.
    var barrier := StaticBody3D.new()
    barrier.collision_layer = 4
    barrier.collision_mask = 0
    barrier.position = Vector3(0, 1.0, 0.55)
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = Vector3(1.3, 2.0, 0.1)
    cs.shape = bs
    barrier.add_child(cs)
    add_child(barrier)
    for i in U_COUNT:
        var s := RackSlot.new()
        s.setup(self, i)
        add_child(s)
        slots.append(s)

func _box(size: Vector3, pos: Vector3, color: Color, layer: int) -> void:
    var body := StaticBody3D.new()
    body.collision_layer = layer
    body.collision_mask = 0
    body.position = pos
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
    add_child(body)

## Muestra/oculta las ranuras verdes (solo si el jugador lleva un equipo).
func set_ghosts(on: bool) -> void:
    ghosts_on = on
    for s in slots:
        s.refresh_ghost()

func try_install(player: Player, u: int) -> void:
    var size := NetDevice.size_u(player.held)
    if size == 0:
        player.toast("Toma un switch o un servidor de las cajas.")
        return
    if u + size > U_COUNT:
        player.toast("No cabe: se sale del rack.")
        return
    for i in range(u, u + size):
        if slots[i].occupied:
            player.toast("Esa zona del rack ya está ocupada.")
            return
    var dev := NetDevice.new()
    dev.setup(player.held, NetSim.next_hostname(player.held))
    dev.rack_u = u
    dev.position = Vector3(0, BASE + (u + size * 0.5) * U, 0)
    add_child(dev)
    for i in range(u, u + size):
        slots[i].set_occupied(true)
    player.toast("%s instalado en U%d (encendido)." % [dev.hostname, u + 1])
    player.held = ""
    NetSim.register_device(dev)
