class_name Port3D
extends Interactable
## Puerto físico. ptype "eth" = RJ45 (LED: gris sin cable, ámbar sin enlace, verde parpadeante con enlace).
## ptype "pwr" = toma de corriente con dirección "in" (entrada) o "out" (salida).

var device: NetDevice
var index := 0
var ptype := "eth"
var pdir := ""
var title := ""
var cable: Cable = null
var link_up := false
var _led_mat := StandardMaterial3D.new()

func setup(dev: NetDevice, idx: int, type: String, dir: String, ttl: String) -> void:
    device = dev
    index = idx
    ptype = type
    pdir = dir
    title = ttl
    name = "Port%d" % idx
    var cs := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = Vector3(0.07, 0.09, 0.06)
    cs.shape = bs
    add_child(cs)
    var sock := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(0.05, 0.04, 0.02)
    sock.mesh = bm
    var sm := StandardMaterial3D.new()
    sm.albedo_color = Color(0.35, 0.2, 0.05) if ptype == "pwr" else Color(0.02, 0.02, 0.02)
    sock.material_override = sm
    add_child(sock)
    var led := MeshInstance3D.new()
    var lm := BoxMesh.new()
    lm.size = Vector3(0.02, 0.01, 0.01)
    led.mesh = lm
    led.position = Vector3(0, 0.035, 0)
    led.material_override = _led_mat
    add_child(led)
    set_process(false)
    update_led()

func plug_pos() -> Vector3:
    return global_transform * Vector3(0, 0, 0.04)

func set_link(up: bool) -> void:
    link_up = up
    set_process(up)
    update_led()

func update_led() -> void:
    if ptype == "pwr":
        if cable == null:
            _led_mat.albedo_color = Color(0.15, 0.15, 0.15)
        else:
            _led_mat.albedo_color = Color(0.1, 0.95, 0.2) if device.powered else Color(0.95, 0.55, 0.0)
    elif link_up:
        _led_mat.albedo_color = Color(0.1, 0.95, 0.2)
    elif cable != null:
        _led_mat.albedo_color = Color(0.95, 0.55, 0.0)
    else:
        _led_mat.albedo_color = Color(0.15, 0.15, 0.15)

func _process(_d: float) -> void:   # parpadeo de actividad (solo Ethernet con enlace)
    var k := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.012 + index * 1.7)
    _led_mat.albedo_color = Color(0.1 * k, 0.95 * k, 0.2 * k)

func get_prompt(player: Player) -> String:
    var name_txt := "%s: %s" % [device.hostname, title]
    if player.held == "cable" or player.held == "pcable":
        return ("%s (ocupado)" % name_txt) if cable != null else ("Conectar cable aquí: %s" % name_txt)
    if cable != null:
        return "Desenchufar cable (%s)" % name_txt
    return "%s (libre)" % name_txt

func interact(player: Player) -> void:
    var held := player.held
    if held == "cable" or held == "pcable":
        var want := "eth" if held == "cable" else "pwr"
        if ptype != want:
            player.toast("Ese cable no encaja: %s es de %s." % [title, "red" if ptype == "eth" else "corriente"])
        elif cable != null:
            player.toast("Ese puerto ya tiene un cable.")
        elif player.cable_from == null:
            player.cable_from = self
            player.toast("Extremo 1 en %s. Ve al otro extremo." % title)
        elif player.cable_from == self:
            player.cable_from = null
            player.toast("Cable cancelado.")
        elif player.cable_from.device == device:
            player.toast("Usa equipos distintos.")
        elif want == "pwr" and player.cable_from.pdir == pdir:
            player.toast("Une una SALIDA de corriente con una ENTRADA.")
        else:
            var c := Cable.new()
            get_tree().current_scene.add_child(c)
            c.connect_ports(player.cable_from, self, want)
            player.cable_from = null
            player.toast("Cable conectado.")
    elif cable != null:
        cable.disconnect_and_free()
        player.toast("Cable desenchufado.")
    else:
        player.toast("Puerto libre. Toma el cable adecuado de las cajas.")
