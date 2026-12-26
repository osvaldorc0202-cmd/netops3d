class_name ACSpot
extends Interactable
## Soporte en la pared para el aire acondicionado. Al instalarlo, la temperatura ambiente baja 28 °C.

var installed := false
var _mat := StandardMaterial3D.new()

func setup() -> void:
    var bs := BoxShape3D.new()
    bs.size = Vector3(1.4, 0.5, 0.3)
    var cs := CollisionShape3D.new()
    cs.shape = bs
    add_child(cs)
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = bs.size
    mi.mesh = bm
    _mat.albedo_color = Color(0.4, 0.9, 1.0, 0.25)
    _mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mi.material_override = _mat
    add_child(mi)

func get_prompt(player: Player) -> String:
    if installed:
        return "Aire acondicionado (activo)"
    return "Instalar aire acondicionado" if player.held == "ac" else "Soporte de aire acondicionado"

func interact(player: Player) -> void:
    if installed:
        player.toast("El aire acondicionado ya enfría la sala.")
    elif player.held == "ac":
        installed = true
        _mat.albedo_color = Color(0.9, 0.93, 0.96)
        _mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
        NetSim.ac_on = true
        player.held = ""
        player.toast("Aire acondicionado instalado: la sala se enfría.")
    else:
        player.toast("Toma el aire acondicionado de las cajas y úsalo aquí.")
