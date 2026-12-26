class_name RackSlot
extends Interactable
## Una unidad (1U) del rack. Al apuntarla con un equipo en la mano, lo instala ahí.

var rack: Rack
var u := 0
var occupied := false
var _ghost: MeshInstance3D

func setup(r: Rack, index: int) -> void:
    rack = r
    u = index
    name = "Slot%d" % index
    var bs := BoxShape3D.new()
    bs.size = Vector3(Rack.WIDTH - 0.1, Rack.U - 0.01, 0.05)
    var cs := CollisionShape3D.new()
    cs.shape = bs
    add_child(cs)
    _ghost = MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = bs.size
    _ghost.mesh = bm
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.2, 1.0, 0.4, 0.2)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    _ghost.material_override = m
    _ghost.visible = false
    add_child(_ghost)
    position = Vector3(0, Rack.BASE + (u + 0.5) * Rack.U, 0.30)

func set_occupied(v: bool) -> void:
    occupied = v
    collision_layer = 0 if v else 2    # ocupada: ya no estorba al rayo
    refresh_ghost()

func refresh_ghost() -> void:
    _ghost.visible = rack.ghosts_on and not occupied

func get_prompt(player: Player) -> String:
    if NetDevice.size_u(player.held) > 0:
        return "Instalar %s en U%d" % [Crate.NAMES[player.held], u + 1]
    return "Ranura U%d libre" % (u + 1)

func interact(player: Player) -> void:
    rack.try_install(player, u)
