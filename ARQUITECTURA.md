# NetOps 3D: Fase 1 (Godot 4.3+)

## Cómo abrirlo
1. Instala Godot 4.3 o superior (versión estándar, GDScript).
2. Importa la carpeta (`project.godot`) y espera a que termine de importar (crea el caché de `class_name`).
3. F5 para jugar en PC (WASD, clic para capturar el mouse, E = usar, Q = soltar, Esc = liberar mouse).
4. Android: Editor > Gestionar plantillas de exportación, instala Android SDK y JDK 17, añade preset "Android" y exporta APK.
   Orientación horizontal ya configurada. Render: GL Compatibility (mejor para móviles de gama media).

## Cómo se juega (Fase 1)
1. Toma un **Switch** de la caja y apunta al rack: aparecen ranuras verdes. Pulsa **Usar** sobre una ranura.
2. Toma un **Servidor** (2U) e instálalo en otra ranura.
3. Toma el **rollo de cable**, apunta a un puerto del servidor (Usar), luego a un puerto del switch (Usar). LED verde = enlace.
4. Apunta al servidor (mano vacía) y pulsa Usar: se abre su terminal.
   `ip addr add 192.168.1.10/24 dev eth0` (puedes usar `sudo`).
5. En la terminal del switch: `ip address 192.168.1.2 255.255.255.0`.
6. `ping 192.168.1.2` desde el servidor. Si quitas el cable: "Destination Host Unreachable".

## Estructura de carpetas
```
netops3d/
  project.godot            # config, autoload NetSim, orientación, renderer móvil
  scenes/main.tscn         # solo un Node3D con main.gd (todo se construye por código)
  scripts/
    main.gd                # sala, luces, cajas, HUD, objetivos
    player/player.gd       # FPS: caminar, mirar, rayo de interacción, inventario (held)
    interact/              # Interactable (base), Crate (cajas)
    hardware/              # Rack, RackSlot, NetDevice, Port3D, Cable
    net/                   # NetSim (autoload), NetIface, TerminalCLI
    ui/                    # TouchControls (joystick/mirar/botones), TerminalUI
```

## Clases principales
| Clase | Responsabilidad |
|---|---|
| `Player` | CharacterBody3D, cámara, RayCast3D (3 m, capas 1+2). `held` = inventario de 1 slot. Señales: `prompt_changed`, `held_changed`, `toast_requested`. |
| `TouchControls` | Joystick flotante (40% izquierdo), deslizar para mirar, botones Usar/Soltar. Emite señales; no conoce al jugador. |
| `Interactable` | Base: `get_prompt(player)` e `interact(player)`. Capa de colisión 2. |
| `Crate` | Entrega un objeto al inventario (`switch`, `server`, `cable`). |
| `Rack` / `RackSlot` | 15U. Cada U es un Interactable; `Rack.try_install` valida espacio y monta el `NetDevice`. |
| `NetDevice` | Switch 1U o servidor 2U. Genera modelo, puertos RJ45 e interfaces lógicas. |
| `Port3D` | Puerto físico con LED (apagado / ámbar / verde). Conectar y desenchufar cables. |
| `Cable` | Conecta dos `Port3D`; se dibuja con curva Bézier colgante. |
| `NetSim` (autoload) | Registra equipos y cables, calcula enlaces (capa física) y alcance L2 por BFS a través de switches. |
| `NetIface` | Interfaz lógica: IP, prefijo, estado admin, carrier. |
| `TerminalCLI` | bash simplificado (servidor) y CLI tipo Cisco (switch). `ping` es corrutina. |
| `TerminalUI` | Panel superior + botones rápidos (Tab, ↑, ↓, ping, ip a, sudo, nano). |

## Capas de colisión
1 = mundo (el jugador y el rayo chocan), 2 = interactuables (solo el rayo), 4 = barreras solo para el jugador (frente del rack).

## Fase 2 (incluida): energía, UPS y temperatura
- Cajas nuevas: **UPS 400 W**, **cable de corriente (naranja)** y **aire acondicionado** (se instala en el soporte de la pared del fondo).
- El UPS (2U) tiene 4 salidas; cada equipo tiene una entrada. Une SALIDA con ENTRADA con el cable naranja. Sin corriente, el equipo está apagado y no abre terminal.
- Consumo: servidor 250 W, switch 30 W. Con dos servidores el UPS se sobrecarga (400 W) y corta la salida.
- Temperatura: la sala sube sin aire (hasta 60 °C). Cada equipo se calienta según su consumo y a 85 °C se apaga por protección térmica (vuelve a 60 °C).
- Terminal: `sensors` (servidor) y `show environment` (switch).

## Instalable (APK)
El APK se compila en la nube con GitHub Actions (archivo `.github/workflows/build-apk.yml`):
1. Crea un repositorio en github.com y sube el contenido de esta carpeta.
2. Pestaña **Actions** > "Compilar APK de Android" > **Run workflow**.
3. Al terminar (unos 5-10 min), abre la ejecución y descarga el artefacto **NetOps3D-apk**: dentro está `NetOps3D.apk`.
4. En el teléfono permite "instalar apps desconocidas" y abre el APK.
Es un APK de depuración (arm64), instalable directamente. Para Play Store hará falta firmarlo con tu propia clave.
Local: abre el proyecto en Godot 4.3, Proyecto > Exportar > Android, o ejecuta `./build_apk.sh`.

## Pendiente (siguientes fases)
Tornillos y herramientas (menú radial), ruido de ventiladores, DHCP/DNS/VLAN/firewall/rutas, contratos de clientes (Modo Carrera),
presupuesto/Sandbox, cables con física real, guardado de partida, modelos low-poly y luces bakeadas.

## Nota honesta
Este código se escribió sin poder ejecutarlo en Godot aquí. Si el editor marca algún error de sintaxis al importar, copia el mensaje y lo corrijo.
