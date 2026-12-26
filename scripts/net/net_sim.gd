extends Node
## AUTOLOAD "NetSim": motor de simulación (energía, temperatura, enlaces físicos y red L2/L3 básica).

signal links_changed
signal ping_succeeded
signal env_changed
signal event(text: String)

const TRIP_TEMP := 85.0      # apagado por protección térmica
const TEMP_RESUME := 60.0

var devices: Array[NetDevice] = []
var cables: Array[Cable] = []
var ping_ok := false
var ac_on := false
var room_temp := 24.0
var _mac_counter := 0
var _host_count := {}
var _acc := 0.0

func next_mac() -> String:
    _mac_counter += 1
    return "02:00:00:00:%02x:%02x" % [_mac_counter >> 8, _mac_counter & 255]

func next_hostname(kind: String) -> String:
    var prefix: String = {"switch": "sw", "server": "srv", "ups": "ups"}.get(kind, "dev")
    _host_count[prefix] = int(_host_count.get(prefix, 0)) + 1
    return "%s-%02d" % [prefix, _host_count[prefix]]

func ambient() -> float:
    return room_temp

func register_device(d: NetDevice) -> void:
    d.temp = room_temp
    devices.append(d)
    refresh_all()

func add_cable(c: Cable) -> void:
    cables.append(c)
    refresh_all()

func remove_cable(c: Cable) -> void:
    cables.erase(c)
    refresh_all()

func refresh_all() -> void:
    refresh_power()
    refresh_links()
    env_changed.emit()

## ENERGÍA: pared -> (UPS) -> equipos. Un UPS se dispara si la demanda supera su capacidad.
func refresh_power() -> void:
    for d in devices:
        if d.kind == "ups":
            var demand := 0
            for c in devices:
                if c != d and c.upstream() == d and not c.thermal_off:
                    demand += c.watts
            d.load_w = demand
            var was := d.overloaded
            d.overloaded = demand > d.capacity
            if d.overloaded and not was:
                event.emit("%s sobrecargado: %d W > %d W. Quita un equipo." % [d.hostname, demand, d.capacity])
    for d in devices:
        if d.kind != "wall":
            d.powered = (d.kind == "ups")      # el UPS toma corriente de la red eléctrica del edificio
    for _pass in 4:                      # propaga la energía por la cadena (máx. 4 saltos)
        for d in devices:
            if d.kind == "wall" or d.kind == "ups":
                continue
            var src := d.upstream()
            d.powered = src != null and src.powered and not (src.kind == "ups" and src.overloaded) and not d.thermal_off
    for d in devices:
        d.update_label()
        for p in d.ports:
            if p.ptype == "pwr":
                p.update_led()

## CAPA FÍSICA: un puerto Ethernet tiene enlace si su cable llega a otro puerto y ambos equipos tienen energía.
func refresh_links() -> void:
    for d in devices:
        for p in d.ports:
            if p.ptype == "eth":
                p.set_link(false)
    for c in cables:
        if c.kind == "eth" and c.port_a.device.powered and c.port_b.device.powered:
            c.port_a.set_link(true)
            c.port_b.set_link(true)
    links_changed.emit()

## TEMPERATURA: cada segundo la sala sube (aire apagado) o baja (aire encendido); cada equipo sigue a la sala + su calor.
func _process(delta: float) -> void:
    _acc += delta
    if _acc < 1.0:
        return
    var dt := _acc
    _acc = 0.0
    room_temp = clampf(room_temp + (-0.5 if ac_on else 0.5) * dt, 22.0, 60.0)
    var changed := false
    for d in devices:
        if d.kind == "wall":
            continue
        var target := room_temp + (d.watts * 0.12 if d.powered else 0.0)
        d.temp += (target - d.temp) * 0.12 * dt
        if d.powered and d.temp >= TRIP_TEMP:
            d.thermal_off = true
            changed = true
            event.emit("%s se apagó por protección térmica (%d °C). Enfría la sala." % [d.hostname, int(d.temp)])
        elif d.thermal_off and d.temp <= TEMP_RESUME:
            d.thermal_off = false
            changed = true
        d.update_label()
    if changed:
        refresh_all()
    else:
        env_changed.emit()

# ---------- utilidades IPv4 ----------
func ip_to_int(ip: String) -> int:
    var parts := ip.split(".")
    if parts.size() != 4:
        return -1
    var v := 0
    for p in parts:
        if not p.is_valid_int():
            return -1
        var n := int(p)
        if n < 0 or n > 255:
            return -1
        v = (v << 8) | n
    return v

func int_to_ip(v: int) -> String:
    return "%d.%d.%d.%d" % [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]

func prefix_mask(prefix: int) -> int:
    return 0 if prefix == 0 else (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF

func mask_to_prefix(mask: String) -> int:
    var m := ip_to_int(mask)
    if m < 0:
        return -1
    var inv := (~m) & 0xFFFFFFFF
    if (inv & (inv + 1)) != 0:
        return -1
    var bits := 0
    while m & 0x80000000:
        bits += 1
        m = (m << 1) & 0xFFFFFFFF
    return bits

func same_subnet(a: String, b: String, prefix: int) -> bool:
    var ia := ip_to_int(a)
    var ib := ip_to_int(b)
    if ia < 0 or ib < 0:
        return false
    var mask := prefix_mask(prefix)
    return (ia & mask) == (ib & mask)

func find_by_ip(ip: String) -> Dictionary:
    for d in devices:
        if not d.powered:
            continue
        for i in d.ifaces:
            if i.ip == ip:
                return {"dev": d, "iface": i}
    return {}

## L2: los switches (con energía) reenvían entre sus puertos Ethernet; los servidores no.
func l2_reachable(src: Port3D, dst_dev: NetDevice, dst_port: Port3D = null) -> bool:
    var visited := {src: true}
    var queue: Array[Port3D] = [src]
    while not queue.is_empty():
        var p: Port3D = queue.pop_front()
        if p.cable == null or not p.link_up or p.ptype != "eth":
            continue
        var q: Port3D = p.cable.other_end(p)
        if q.device == dst_dev and (dst_port == null or q == dst_port):
            return true
        if q.device.kind == "switch" and q.device.powered:
            for sp in q.device.ports:
                if sp != q and sp.ptype == "eth" and not visited.has(sp):
                    visited[sp] = true
                    queue.append(sp)
    return false
