class_name TerminalCLI
extends RefCounted
## Intérprete de comandos de un equipo: bash simplificado (servidor) o CLI estilo Cisco (switch).
## Emite texto por señales; la UI solo pinta. `run()` es una corrutina (ping espera entre paquetes).

signal printed(text: String)
signal cleared
signal exit_requested

var dev: NetDevice
var tree: SceneTree

func _init(d: NetDevice, t: SceneTree) -> void:
    dev = d
    tree = t

func prompt() -> String:
    if dev.kind == "switch":
        return "%s> " % dev.hostname
    return "admin@%s:~$ " % dev.hostname

func banner() -> String:
    return "NetOps 3D - consola de %s\nEscribe 'help' para ver los comandos." % dev.hostname

func _p(t: String) -> void:
    printed.emit(t)

func run(line: String) -> void:
    var a: Array = Array(line.strip_edges().split(" ", false))
    if a.is_empty():
        return
    if not dev.powered:
        _p("Conexión perdida: %s se quedó sin energía." % dev.hostname)
        exit_requested.emit()
        return
    if a[0] == "sudo":            # todos somos admin: sudo se acepta y se ignora
        a.remove_at(0)
        if a.is_empty():
            return
    var cmd: String = a[0]
    match cmd:
        "clear": cleared.emit()
        "exit", "logout": exit_requested.emit()
        "hostname": _hostname(a)
        "ping": await _ping(a)
        "help": _help()
        _:
            if dev.kind == "switch":
                _switch_cmd(a)
            else:
                _linux_cmd(a)

func _help() -> void:
    if dev.kind == "switch":
        _p("Comandos: show interfaces status | show ip interface brief\n  ip address <ip> <mascara> | show environment | ping <ip> | hostname <nombre> | clear | exit")
    else:
        _p("Comandos: ip a | ip addr add <ip>/<n> dev <if> | ip addr del <ip>/<n> dev <if>\n  ip link set <if> up|down | ip route | arp -n | ethtool <if>\n  ping [-c N] <ip> | sensors | hostname [nombre] | nano | clear | exit")

func _hostname(a: Array) -> void:
    if a.size() > 1:
        dev.set_hostname(a[1])
    else:
        _p(dev.hostname)

# ---------------- Servidor Linux ----------------
func _linux_cmd(a: Array) -> void:
    match a[0]:
        "whoami": _p("admin")
        "sensors": _p("coretemp-isa-0000\nPackage: +%.1f °C  (crit = +%.1f °C)\nPotencia: %d W" % [dev.temp, NetSim.TRIP_TEMP, dev.watts])
        "nano": _p("nano: el editor llega en la Fase 2 (editar /etc/netplan).")
        "ip": _ip(a)
        "arp": _arp()
        "ethtool":
            var i: NetIface = dev.get_iface(a[1]) if a.size() > 1 else null
            if i == null:
                _p("Cannot get device settings: No such device")
            else:
                _p("Settings for %s:\n    Speed: %s\n    Link detected: %s" % [i.name, "1000Mb/s" if i.carrier() else "Unknown!", "yes" if i.carrier() else "no"])
        _: _p("bash: %s: command not found" % a[0])

func _ip(a: Array) -> void:
    var sub: String = a[1] if a.size() > 1 else "a"
    if sub in ["a", "addr", "address"]:
        if a.size() >= 6 and (a[2] == "add" or a[2] == "del"):
            _ip_addr_change(a)
        else:
            _p(_ip_show())
    elif sub == "link":
        if a.size() >= 5 and a[2] == "set":
            var i := dev.get_iface(a[3])
            if i == null:
                _p("Cannot find device \"%s\"" % a[3])
            elif a[4] == "up" or a[4] == "down":
                i.admin_up = (a[4] == "up")
            else:
                _p("Error: argumento \"%s\" no válido (usa up o down)" % a[4])
        else:
            _p(_ip_show())
    elif sub in ["route", "r"]:
        var out := ""
        for i in dev.ifaces:
            if i.has_ip() and i.admin_up:
                var net := NetSim.int_to_ip(NetSim.ip_to_int(i.ip) & NetSim.prefix_mask(i.prefix))
                out += "%s/%d dev %s proto kernel scope link src %s%s\n" % [net, i.prefix, i.name, i.ip, "" if i.carrier() else " linkdown"]
        _p(out.strip_edges() if out != "" else "(sin rutas)")
    elif sub in ["neigh", "n"]:
        _arp()
    else:
        _p("Object \"%s\" is unknown, try \"ip help\"." % sub)

func _ip_show() -> String:
    var s := "1: lo: <LOOPBACK,UP,LOWER_UP> mtu 65536 state UNKNOWN\n    inet 127.0.0.1/8 scope host lo\n"
    var n := 2
    for i in dev.ifaces:
        s += "%d: %s: %s mtu 1500 qdisc fq_codel state %s\n    link/ether %s brd ff:ff:ff:ff:ff:ff\n" % [n, i.name, i.flags(), i.state(), i.mac]
        if i.has_ip():
            s += "    inet %s/%d scope global %s\n" % [i.ip, i.prefix, i.name]
        n += 1
    return s.strip_edges(false, true)

## ip addr add|del 192.168.1.10/24 dev eth0
func _ip_addr_change(a: Array) -> void:
    var parts: PackedStringArray = String(a[3]).split("/")
    var i := dev.get_iface(a[5])
    if i == null:
        _p("Cannot find device \"%s\"" % a[5])
        return
    if parts.size() != 2 or NetSim.ip_to_int(parts[0]) < 0 or not parts[1].is_valid_int() or int(parts[1]) < 0 or int(parts[1]) > 32:
        _p("Error: formato inválido. Ejemplo: ip addr add 192.168.1.10/24 dev eth0")
        return
    if a[2] == "add":
        i.ip = parts[0]
        i.prefix = int(parts[1])
    elif i.ip == parts[0]:
        i.ip = ""
    else:
        _p("Error: dirección no asignada a %s" % i.name)

func _arp() -> void:
    if dev.arp.is_empty():
        _p("(tabla ARP vacía: haz ping a otro equipo)")
        return
    var out := "Address          HWaddress\n"
    for ip in dev.arp:
        out += "%s %s\n" % [String(ip).rpad(16), dev.arp[ip]]
    _p(out.strip_edges(false, true))

# ---------------- Switch (estilo Cisco) ----------------
func _switch_cmd(a: Array) -> void:
    var line := " ".join(PackedStringArray(a))
    var v := dev.get_iface("vlan1")
    if line == "show interfaces status":
        var out := "Port    Status       Speed\n"
        for p in dev.ports:
            if p.ptype != "eth":
                continue
            out += "Gi0/%d   %s %s\n" % [p.index + 1, ("connected" if p.link_up else "notconnect").rpad(12), "1000" if p.link_up else "auto"]
        _p(out.strip_edges(false, true))
    elif line == "show environment":
        _p("Temperatura: %.1f °C (crit %.1f)\nConsumo: %d W" % [dev.temp, NetSim.TRIP_TEMP, dev.watts])
    elif line == "show ip interface brief":
        _p("Interface  IP-Address       Status\nVlan1      %s  %s" % [(v.ip if v.has_ip() else "unassigned").rpad(15), "up" if (v.has_ip() and v.carrier()) else "down"])
    elif a[0] == "ip" and a.size() >= 4 and a[1] == "address":
        var pre := NetSim.mask_to_prefix(a[3])
        if NetSim.ip_to_int(a[2]) < 0 or pre < 0:
            _p("% Invalid input detected. Ejemplo: ip address 192.168.1.2 255.255.255.0")
        else:
            v.ip = a[2]
            v.prefix = pre
    else:
        _p("% Invalid input detected (escribe 'help')")

# ---------------- ping (L2 + ARP simulado) ----------------
func _egress_for(target: String) -> NetIface:
    for i in dev.ifaces:
        if i.has_ip() and NetSim.same_subnet(i.ip, target, i.prefix):
            return i
    return null

func _reachable(egress: NetIface, dst: Dictionary) -> bool:
    if dst.is_empty():
        return false
    var di: NetIface = dst["iface"]
    var ddev: NetDevice = dst["dev"]
    if not (egress.admin_up and egress.carrier() and di.admin_up and di.carrier()):
        return false
    if not NetSim.same_subnet(egress.ip, di.ip, di.prefix):
        return false
    if egress.port != null:
        return NetSim.l2_reachable(egress.port, ddev, di.port)
    for p in dev.ports:      # origen = interfaz virtual del switch: sale por cualquier puerto con enlace
        if p.link_up and NetSim.l2_reachable(p, ddev, di.port):
            return true
    return false

func _ping(a: Array) -> void:
    var target := ""
    var count := 4
    var k := 1
    while k < a.size():
        if a[k] == "-c" and k + 1 < a.size():
            count = clampi(int(a[k + 1]), 1, 10)
            k += 2
        else:
            target = a[k]
            k += 1
    if target == "":
        _p("Uso: ping [-c N] <ip>")
        return
    if NetSim.ip_to_int(target) < 0:
        _p("ping: %s: Name or service not known" % target)
        return
    for i in dev.ifaces:
        if i.ip == target:       # ping a uno mismo
            _p("64 bytes from %s: icmp_seq=1 ttl=64 time=0.03 ms" % target)
            return
    var egress := _egress_for(target)
    if egress == null:
        _p("ping: connect: Network is unreachable")
        return
    _p("PING %s (%s) 56(84) bytes of data." % [target, target])
    var dst := NetSim.find_by_ip(target)
    var ok := _reachable(egress, dst)
    var got := 0
    for seq in range(1, count + 1):
        await tree.create_timer(0.5).timeout
        if ok:
            got += 1
            _p("64 bytes from %s: icmp_seq=%d ttl=64 time=%.2f ms" % [target, seq, randf_range(0.25, 0.9)])
        else:
            _p("From %s icmp_seq=%d Destination Host Unreachable" % [egress.ip, seq])
    _p("--- %s ping statistics ---\n%d packets transmitted, %d received, %d%% packet loss" % [target, count, got, 100 - int(100.0 * got / count)])
    if ok:
        dev.arp[target] = (dst["iface"] as NetIface).mac
        if not NetSim.ping_ok:
            NetSim.ping_ok = true
            NetSim.ping_succeeded.emit()
