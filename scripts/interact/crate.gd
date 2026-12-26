class_name Crate
extends Interactable
## Caja de suministros: al usarla, el jugador toma ese objeto en la mano (inventario de 1 slot).

const NAMES := {
    "switch": "Switch 8 puertos (1U)",
    "server": "Servidor (2U)",
    "cable": "Cable Ethernet Cat6 (red)",
    "pcable": "Cable de corriente",
    "ups": "SAI/UPS (2U, 400 W)",
    "ac": "Aire acondicionado",
}
var kind := "switch"

func setup(k: String, color: Color) -> void:
    kind = k
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = Vector3(0.6, 0.6, 0.6)
    cs.shape = bs
    add_child(cs)
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = bs.size
    mi.mesh = bm
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    mi.material_override = m
    add_child(mi)
    var l := Label3D.new()
    l.text = NAMES[k]
    l.font_size = 48
    l.pixel_size = 0.004
    l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    l.position = Vector3(0, 0.6, 0)
    add_child(l)

func get_prompt(_player: Player) -> String:
    return "Tomar: %s" % NAMES[kind]

func interact(player: Player) -> void:
    player.cable_from = null
    player.held = kind
    player.toast("Llevas: %s" % NAMES[kind])
