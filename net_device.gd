class_name NetDevice
extends Interactable
## Equipo: switch (1U), servidor (2U), UPS (2U) o tomacorriente de pared ("wall").
## Tiene energía (watts), temperatura y apagado térmico.

const U := 0.12
var kind := "server"
var hostname := ""
var rack_u := 0
var powered := false
var watts := 0
var capacity := 0          # UPS: vatios máximos
var load_w := 0            # UPS: demanda actual
var overloaded := false    # UPS sobrecargado
var temp := 24.0
var thermal_off := false
var ports: Array[Port3D] = []
var ifaces: Array[NetIface] = []
var arp := {}
var _label: Label3D
var _pled := StandardMaterial3D.new()
var _front := 0.35

static func size_u(k: String) -> int:
    match k:
        "switch": return 1
        "server", "ups": return 2
    return 0

func setup(k: String, host: String) -> void:
    kind = k
    hostname = host
    name = host
    watts = {"switch": 30, "server": 250, "ups": 25, "wall": 0}[k]
    capacity = 400 if k == "ups" else 0
    powered = (k == "wall")
    var w := 0.9
    var h := size_u(k) * U - 0.01
    var dp := 0.7
    if k == "wall":
        w = 0.3
        h = 0.4
        dp = 0.1
    _front = dp * 0.5
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = Vector3(w, h, dp)
    cs.shape = bs
    add_child(cs)
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = bs.size
    mi.mesh = bm
    var m := StandardMaterial3D.new()
    m.albedo_color = {"switch": Color(0.18, 0.42, 0.36), "server": Color(0.22, 0.26, 0.36), "ups": Color(0.4, 0.34, 0.1), "wall": Color(0.75, 0.75, 0.7)}[k]
    mi.material_override = m
    add_child(mi)
    _label = Label3D.new()
    _label.text = "Pared 220V" if k == "wall" else host
    _label.font_size = 40
    _label.pixel_size = 0.0012
    _label.position = Vector3(0, 0.3, _front + 0.002) if k == "wall" else Vector3(-0.28, 0, _front + 0.002)
    add_child(_label)
    if k != "wall":
        var led := MeshInstance3D.new()
        var lm := SphereMesh.new()
        lm.radius = 0.012
        lm.height = 0.024
        led.mesh = lm
        led.material_override = _pled
        led.position = Vector3(-0.42, h * 0.5 - 0.02, _front + 0.002)
        add_child(led)
    # ---- puertos (primero Ethernet, luego corriente) ----
    match k:
        "switch":
            for i in 8:
                _add_port("eth", "", "puerto %d" % (i + 1), Vector2(-0.12 + 0.07 * i, 0))
            _add_port("pwr", "in", "entrada de corriente", Vector2(0.43, 0))
            _add_iface("vlan1", null)      # IP de gestión
        "server":
            for i in 2:
                _add_port("eth", "", "puerto %d (eth%d)" % [i + 1, i], Vector2(0.1 + 0.1 * i, 0))
            _add_port("pwr", "in", "entrada de corriente", Vector2(0.35, 0))
            for i in 2:
                _add_iface("eth%d" % i, ports[i])
        "ups":
            for i in 4:
                _add_port("pwr", "out", "salida de corriente %d" % (i + 1), Vector2(-0.05 + 0.09 * i, 0))
        "wall":
            _add_port("pwr", "out", "toma de pared", Vector2(0, 0))
    update_label()

func _add_port(type: String, dir: String, ttl: String, pos: Vector2) -> void:
    var p := Port3D.new()
    p.setup(self, ports.size(), type, dir, ttl)
    p.position = Vector3(pos.x, pos.y, _front + 0.01)
    add_child(p)
    ports.append(p)

func _add_iface(n: String, port: Port3D) -> void:
    var ifc := NetIface.new()
    ifc.dev = self
    ifc.name = n
    ifc.mac = NetSim.next_mac()
    ifc.port = port
    ifaces.append(ifc)

func get_iface(n: String) -> NetIface:
    for i in ifaces:
        if i.name == n:
            return i
    return null

## Equipo del que recibe corriente (el que está al otro lado de su cable de entrada).
func upstream() -> NetDevice:
    for p in ports:
        if p.ptype == "pwr" and p.pdir == "in" and p.cable != null:
            return p.cable.other_end(p).device
    return null

func update_label() -> void:
    if kind == "wall":
        return
    var t := clampf((temp - 40.0) / 45.0, 0.0, 1.0)     # verde -> rojo según temperatura
    _label.modulate = Color(0.3 + 0.7 * t, 1.0 - 0.7 * t, 0.3)
    _pled.albedo_color = Color(0.2, 1.0, 0.3) if powered else Color(1.0, 0.2, 0.2)

func set_hostname(h: String) -> void:
    hostname = h
    _label.text = h

func get_prompt(_player: Player) -> String:
    match kind:
        "wall": return "Tomacorriente de pared"
        "ups": return "%s: %d/%d W%s" % [hostname, load_w, capacity, " (SOBRECARGADO)" if overloaded else ""]
    return "Abrir terminal de %s (%d°C%s)" % [hostname, int(temp), "" if powered else ", apagado"]

func interact(player: Player) -> void:
    if kind == "wall":
        player.toast("Tomacorriente de pared. Conecta un cable de corriente naranja aquí.")
    elif player.held != "":
        player.toast("Suelta lo que llevas (botón Soltar) para usar el equipo.")
    elif kind == "ups":
        var state := "SOBRECARGADO: quita equipos" if overloaded else ("sin entrada de corriente" if not powered else "normal")
        player.toast("%s: carga %d de %d W, estado %s." % [hostname, load_w, capacity, state])
    elif not powered:
        player.toast("%s está apagado%s." % [hostname, " por protección térmica (enciende el aire)" if thermal_off else ": revisa su cable de corriente"])
    else:
        player.open_terminal(self)
