"""Genera la sección [input] de project.godot (formato serializado de Godot).
Se ejecuta una sola vez; el resultado queda en project.godot (documentado en README)."""
import sys


def tecla(phys):
    return (
        'Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,'
        '"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,'
        f'"keycode":0,"physical_keycode":{phys},"key_label":0,"unicode":0,"location":0,"echo":false,"script":null)'
    )


def eje(axis, val):
    return (
        'Object(InputEventJoypadMotion,"resource_local_to_scene":false,"resource_name":"","device":-1,'
        f'"axis":{axis},"axis_value":{val},"script":null)'
    )


def boton(idx):
    return (
        'Object(InputEventJoypadButton,"resource_local_to_scene":false,"resource_name":"","device":-1,'
        f'"button_index":{idx},"pressed":false,"pressure":0.0,"script":null)'
    )


# Códigos físicos de Godot: A=65 D=68 S=83 W=87, Esc=4194305, P=80, flechas 4194319..4194322
acciones = {
    "move_left": [tecla(65), tecla(4194319), eje(0, "-1.0"), boton(13)],
    "move_right": [tecla(68), tecla(4194321), eje(0, "1.0"), boton(14)],
    "move_up": [tecla(87), tecla(4194320), eje(1, "-1.0"), boton(11)],
    "move_down": [tecla(83), tecla(4194322), eje(1, "1.0"), boton(12)],
    "pause": [tecla(4194305), tecla(80), boton(6)],
}
out = "[input]\n\n"
for nombre, evs in acciones.items():
    out += f'{nombre}={{\n"deadzone": 0.2,\n"events": [{", ".join(evs)}]\n}}\n'
sys.stdout.write(out)
