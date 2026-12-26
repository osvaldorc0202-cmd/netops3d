class_name NetIface
extends RefCounted
## Interfaz de red lógica (eth0, vlan1...). Une la "capa lógica" (IP) con la "capa física" (Port3D).

var dev: NetDevice
var name := "eth0"
var mac := ""
var ip := ""
var prefix := 24
var admin_up := true        # estado administrativo (ip link set ... up/down)
var port: Port3D = null     # null = interfaz virtual (gestión del switch)

func has_ip() -> bool:
    return ip != ""

## ¿Hay enlace físico? (cable conectado + ambos extremos encendidos)
func carrier() -> bool:
    if port != null:
        return port.link_up
    if dev == null:
        return false
    for p in dev.ports:
        if p.link_up:
            return true
    return false

func flags() -> String:
    if not admin_up:
        return "<BROADCAST,MULTICAST>"
    return "<BROADCAST,MULTICAST,UP,LOWER_UP>" if carrier() else "<NO-CARRIER,BROADCAST,MULTICAST,UP>"

func state() -> String:
    return "UP" if (admin_up and carrier()) else "DOWN"
