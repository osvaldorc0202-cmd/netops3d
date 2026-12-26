class_name Cable
extends Node3D
## Cable Ethernet punto a punto. Se dibuja como una curva (Bézier) que cuelga con peso,
## hecha de segmentos de cilindro (barato para móviles; sin físicas reales en Fase 1).

var port_a: Port3D
var port_b: Port3D
var kind := "eth"     # "eth" (azul) o "pwr" (naranja, más grueso)

func connect_ports(a: Port3D, b: Port3D, k: String = "eth") -> void:
    kind = k
    port_a = a
    port_b = b
    a.cable = self
    b.cable = self
    _build()
    NetSim.add_cable(self)

func other_end(p: Port3D) -> Port3D:
    return port_b if p == port_a else port_a

func disconnect_and_free() -> void:
    port_a.cable = null
    port_b.cable = null
    NetSim.remove_cable(self)
    queue_free()

func _build() -> void:
    var a := port_a.plug_pos()
    var b := port_b.plug_pos()
    # Punto de control: más cerca del suelo (peso) y hacia el jugador (+Z).
    var ctrl := (a + b) * 0.5
    ctrl.y = maxf(0.05, ctrl.y - 0.25 - a.distance_to(b) * 0.2)
    ctrl.z += 0.35
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(1.0, 0.55, 0.1) if kind == "pwr" else Color(0.2, 0.55, 1.0)
    var prev := a
    var steps := 14
    for i in range(1, steps + 1):
        var t := float(i) / steps
        var pt := a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t)   # Bézier cuadrática
        _segment(prev, pt, mat)
        prev = pt

func _segment(a: Vector3, b: Vector3, mat: Material) -> void:
    var seg_len := a.distance_to(b)
    if seg_len < 0.001:
        return
    var cm := CylinderMesh.new()
    var r := 0.014 if kind == "pwr" else 0.009
    cm.top_radius = r
    cm.bottom_radius = r
    cm.height = seg_len
    cm.radial_segments = 6
    cm.rings = 0
    var mi := MeshInstance3D.new()
    mi.mesh = cm
    mi.material_override = mat
    add_child(mi)
    mi.position = (a + b) * 0.5
    var dir := (b - a) / seg_len
    var axis := Vector3.UP.cross(dir)
    if axis.length() < 0.0001:
        if dir.y < 0.0:
            mi.rotation.x = PI
    else:
        mi.basis = Basis(axis.normalized(), Vector3.UP.angle_to(dir))
