class_name Interactable
extends StaticBody3D
## Base de todo lo que el jugador puede apuntar y usar (cajas, ranuras, puertos, equipos).
## Vive en la capa de colisión 2: solo el rayo del jugador la ve, el jugador la atraviesa.

func _init() -> void:
    collision_layer = 2
    collision_mask = 0

## Texto que se muestra bajo la mira cuando el jugador apunta aquí.
func get_prompt(_player: Player) -> String:
    return ""

## Se llama al pulsar "Usar" (botón táctil o tecla E).
func interact(_player: Player) -> void:
    pass
