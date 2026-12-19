#!/usr/bin/env python3
"""Genera los sprites provisionales de pixel art de Cementerio de los Bytes.

Solo ESCRIBE los archivos que no existen (los de la Fase 1 no se tocan).
Paleta fija de resources/palette.gd (máx. 16 colores). PNG RGBA sin dependencias.

Uso: python3 -I tools/gen_sprites.py   (desde la raíz del proyecto)
"""
import math
import os
import struct
import zlib

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Character -> (r, g, b). '.' = transparente. Paleta fija del juego.
PAL = {
    "f": (0x0B, 0x0F, 0x1A),  # fondo
    "p": (0x14, 0x1B, 0x2E),  # panel
    "G": (0x2A, 0x33, 0x50),  # gris_oscuro
    "g": (0x8A, 0x94, 0xA8),  # gris
    "b": (0xE8, 0xF0, 0xFF),  # blanco
    "v": (0x39, 0xFF, 0x14),  # verde
    "V": (0x0F, 0x7A, 0x12),  # verde_oscuro
    "c": (0x00, 0xE5, 0xFF),  # cian
    "C": (0x00, 0x7F, 0x94),  # cian_oscuro
    "m": (0xFF, 0x2B, 0xD6),  # magenta
    "M": (0x8A, 0x16, 0x75),  # magenta_oscuro
    "a": (0xFF, 0xD4, 0x00),  # amarillo
    "n": (0xFF, 0x8A, 0x00),  # naranja
    "r": (0xFF, 0x3B, 0x30),  # rojo
    "R": (0x8A, 0x1F, 0x1A),  # rojo_oscuro
    "k": (0x00, 0x00, 0x00),  # negro
}


def lienzo(w, h):
    return [["." for _ in range(w)] for _ in range(h)]


def rect(g, x0, y0, x1, y1, ch):
    for y in range(max(0, y0), min(len(g), y1 + 1)):
        for x in range(max(0, x0), min(len(g[0]), x1 + 1)):
            g[y][x] = ch


def circulo(g, cx, cy, r, ch):
    h, w = len(g), len(g[0])
    r2 = r * r
    for y in range(max(0, cy - r), min(h, cy + r + 1)):
        for x in range(max(0, cx - r), min(w, cx + r + 1)):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r2:
                g[y][x] = ch


def anillo(g, cx, cy, r, grosor, ch):
    h, w = len(g), len(g[0])
    for y in range(max(0, cy - r - grosor), min(h, cy + r + grosor + 1)):
        for x in range(max(0, cx - r - grosor), min(w, cx + r + grosor + 1)):
            d2 = (x - cx) ** 2 + (y - cy) ** 2
            if (r - grosor) ** 2 <= d2 <= (r + grosor) ** 2:
                g[y][x] = ch


def linea(g, x0, y0, x1, y1, ch):
    dx, dy = abs(x1 - x0), abs(y1 - y0)
    sx = 1 if x0 < x1 else -1
    sy = 1 if y0 < y1 else -1
    err = dx - dy
    x, y = x0, y0
    while True:
        if 0 <= y < len(g) and 0 <= x < len(g[0]):
            g[y][x] = ch
        if x == x1 and y == y1:
            break
        e2 = 2 * err
        if e2 > -dy:
            err -= dy
            x += sx
        if e2 < dx:
            err += dx
            y += sy


def filas(txt):
    """Convierte una lista de strings (una fila por elemento) en lienzo."""
    return [list(fila) for fila in txt]


def escribir_png(ruta, g):
    h, w = len(g), len(g[0])
    filas_bytes = b""
    for fila in g:
        filas_bytes += b"\x00"
        for ch in fila:
            c = PAL.get(ch)
            if c is None:
                filas_bytes += bytes((0, 0, 0, 0))
            else:
                filas_bytes += bytes((c[0], c[1], c[2], 255))

    def chunk(tipo, datos):
        c = struct.pack(">I", len(datos)) + tipo + datos
        return c + struct.pack(">I", zlib.crc32(tipo + datos) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr)
           + chunk(b"IDAT", zlib.compress(filas_bytes, 9)) + chunk(b"IEND", b""))
    try:
        os.makedirs(os.path.dirname(ruta), exist_ok=True)
        with open(ruta, "wb") as fh:
            fh.write(png)
    except OSError as exc:
        raise SystemExit(f"no se pudo escribir {ruta}: {exc}") from exc


def sprite(ruta, g):
    destino = os.path.join(RAIZ, "assets", ruta)
    if os.path.exists(destino):
        print("ya existe (no se toca): assets/" + ruta)
        return
    escribir_png(destino, g)
    print("generado: assets/" + ruta)


# --- Iconos de armas (16x16, assets/ui) --------------------------------------

def icono_ping():
    g = lienzo(16, 16)
    linea(g, 2, 8, 6, 8, "C")
    circulo(g, 9, 8, 3, "c")
    circulo(g, 9, 8, 1, "b")
    return g


def icono_firewall():
    g = lienzo(16, 16)
    anillo(g, 8, 8, 6, 1, "n")
    anillo(g, 8, 8, 4, 1, "R")
    rect(g, 7, 7, 9, 9, "n")
    return g


def icono_emp():
    g = lienzo(16, 16)
    for ang in range(0, 360, 45):
        x = int(8 + math.cos(math.radians(ang)) * 6)
        y = int(8 + math.sin(math.radians(ang)) * 6)
        linea(g, 8, 8, x, y, "c")
    circulo(g, 8, 8, 2, "a")
    return g


def icono_scan():
    g = lienzo(16, 16)
    linea(g, 1, 8, 14, 8, "v")
    rect(g, 5, 5, 10, 6, "V")
    rect(g, 6, 10, 9, 11, "V")
    circulo(g, 8, 8, 1, "b")
    return g


def icono_dron():
    g = lienzo(16, 16)
    rect(g, 6, 6, 9, 9, "m")
    circulo(g, 3, 3, 1, "M")
    circulo(g, 12, 3, 1, "M")
    circulo(g, 3, 12, 1, "M")
    circulo(g, 12, 12, 1, "M")
    linea(g, 4, 4, 6, 6, "M")
    linea(g, 11, 4, 9, 6, "M")
    linea(g, 4, 11, 6, 9, "M")
    linea(g, 11, 11, 9, 9, "M")
    return g


def icono_sudo():
    g = lienzo(16, 16)
    rect(g, 2, 3, 13, 12, "R")
    rect(g, 3, 4, 12, 11, "k")
    linea(g, 4, 6, 6, 8, "r")   # ">"
    linea(g, 6, 8, 4, 10, "r")
    rect(g, 8, 9, 10, 9, "r")   # "_"
    return g


def icono_ping_of_death():
    g = icono_ping()
    anillo(g, 8, 8, 7, 1, "m")
    return g


def icono_great_firewall():
    g = lienzo(16, 16)
    anillo(g, 8, 8, 7, 1, "r")
    anillo(g, 8, 8, 5, 1, "n")
    anillo(g, 8, 8, 3, 1, "a")
    rect(g, 7, 7, 9, 9, "b")
    return g


def icono_blackout():
    g = lienzo(16, 16)
    circulo(g, 8, 8, 6, "k")
    anillo(g, 8, 8, 6, 1, "a")
    for ang in range(0, 360, 60):
        x = int(8 + math.cos(math.radians(ang)) * 4)
        y = int(8 + math.sin(math.radians(ang)) * 4)
        linea(g, 8, 8, x, y, "a")
    return g


def icono_deep_scan():
    g = icono_scan()
    anillo(g, 8, 8, 7, 1, "c")
    rect(g, 7, 7, 9, 9, "b")
    return g


# --- Iconos de pasivos (16x16, assets/ui) ------------------------------------

def icono_ram():
    g = lienzo(16, 16)
    rect(g, 2, 5, 13, 10, "V")
    rect(g, 3, 6, 12, 9, "v")
    for x in (4, 6, 8, 10):
        rect(g, x, 7, x, 8, "k")
    rect(g, 3, 10, 12, 11, "G")
    return g


def icono_cpu():
    g = lienzo(16, 16)
    rect(g, 4, 4, 11, 11, "a")
    rect(g, 6, 6, 9, 9, "k")
    for x in (5, 7, 9, 10):
        rect(g, x, 2, x, 3, "g")
        rect(g, x, 12, x, 13, "g")
        rect(g, 2, x, 3, x, "g")
        rect(g, 12, x, 13, x, "g")
    return g


def icono_ssd():
    g = lienzo(16, 16)
    rect(g, 3, 4, 12, 11, "C")
    rect(g, 4, 5, 11, 10, "c")
    rect(g, 5, 6, 7, 8, "C")
    rect(g, 8, 6, 10, 8, "C")
    rect(g, 5, 9, 10, 9, "f")
    return g


def icono_ventilador():
    g = lienzo(16, 16)
    anillo(g, 8, 8, 6, 1, "V")
    circulo(g, 8, 8, 1, "b")
    for ang in (45, 135, 225, 315):
        x = int(8 + math.cos(math.radians(ang)) * 4)
        y = int(8 + math.sin(math.radians(ang)) * 4)
        circulo(g, x, y, 2, "v")
    return g


def icono_usb():
    g = lienzo(16, 16)
    rect(g, 4, 6, 11, 9, "m")
    rect(g, 11, 5, 13, 10, "M")
    rect(g, 5, 7, 6, 8, "k")
    rect(g, 8, 7, 9, 8, "k")
    linea(g, 2, 8, 4, 8, "m")
    return g


def icono_power():
    g = lienzo(16, 16)
    # Rayo amarillo.
    puntos = [(9, 2), (7, 6), (9, 6), (6, 13), (8, 8), (6, 8)]
    for i in range(len(puntos) - 1):
        linea(g, puntos[i][0], puntos[i][1], puntos[i + 1][0], puntos[i + 1][1], "a")
    circulo(g, 8, 8, 1, "b")
    anillo(g, 8, 8, 7, 1, "R")
    return g


# --- Proyectiles y efectos (assets/sprites) ----------------------------------

def proyectil_sudo():
    g = lienzo(12, 12)
    # Flecha roja apuntando a la derecha.
    for x in range(1, 9):
        rect(g, x, 5, x, 6, "r")
    linea(g, 7, 2, 10, 5, "r")
    linea(g, 7, 9, 10, 6, "r")
    rect(g, 10, 5, 10, 6, "a")
    rect(g, 1, 5, 2, 6, "R")
    return g


def proyectil_dron():
    g = lienzo(8, 8)
    circulo(g, 4, 4, 2, "m")
    circulo(g, 4, 4, 1, "b")
    return g


def onda_anillo():
    g = lienzo(16, 16)
    anillo(g, 8, 8, 7, 0, "b")
    anillo(g, 8, 8, 5, 0, "c")
    return g


# --- Fase 3 (T6): enemigos nuevos, élite y jefe ------------------------------

def desintegrar(g, semilla, intensidad):
    """Quita píxeles con un patrón determinista (intensidad 0..1): frames de
    desintegración crecientes para la animación de muerte."""
    h, w = len(g), len(g[0])
    for y in range(h):
        for x in range(w):
            if g[y][x] != ".":
                v = (x * 73 + y * 151 + semilla * 977) % 1000
                if v < intensidad * 1000:
                    g[y][x] = "."
    return g


def _troyano_cuerpo(g):
    # Bloque macizo rojo oscuro: tanque lento. Ojos amarillos, ranura oscura.
    rect(g, 5, 2, 10, 4, "r")
    rect(g, 6, 3, 6, 3, "a")
    rect(g, 9, 3, 9, 3, "a")
    rect(g, 3, 5, 12, 11, "R")
    rect(g, 4, 6, 11, 7, "r")
    rect(g, 6, 9, 9, 9, "k")


def troyano_walk(paso):
    g = lienzo(16, 16)
    _troyano_cuerpo(g)
    for i, x in enumerate([4, 6, 9, 11]):
        largo = 2 if (i + paso) % 2 == 0 else 1
        for dy in range(largo):
            g[12 + dy][x] = "G"
    return g


def troyano_death(paso):
    g = lienzo(16, 16)
    _troyano_cuerpo(g)
    return desintegrar(g, paso + 1, 0.2 + paso * 0.25)


def _popup_ventana(g, cursor_x):
    # Ventana: borde cian, interior panel, barra de título con botón rojo.
    rect(g, 2, 3, 13, 13, "c")
    rect(g, 3, 4, 12, 12, "p")
    rect(g, 3, 4, 12, 5, "C")
    rect(g, 11, 4, 12, 5, "r")
    rect(g, 4, 7, 11, 7, "g")
    rect(g, 4, 9, 9, 9, "g")
    rect(g, cursor_x, 11, cursor_x + 1, 11, "v")  # cursor parpadeante


def popup_walk(paso):
    g = lienzo(16, 16)
    _popup_ventana(g, 4 + (paso % 2) * 2)
    return g


def popup_death(paso):
    g = lienzo(16, 16)
    _popup_ventana(g, 5)
    return desintegrar(g, paso + 11, 0.2 + paso * 0.25)


def _spam_sobre(g, jx):
    # Sobre pequeño naranja con jitter horizontal (vibración del enjambre).
    rect(g, 4 + jx, 5, 11 + jx, 11, "n")
    rect(g, 5 + jx, 6, 10 + jx, 6, "a")
    linea(g, 4 + jx, 5, 7 + jx, 8, "a")
    linea(g, 11 + jx, 5, 8 + jx, 8, "a")
    rect(g, 7 + jx, 9, 8 + jx, 9, "k")


def spam_walk(paso):
    g = lienzo(16, 16)
    _spam_sobre(g, (paso % 3) - 1)  # -1, 0, 1, 0
    return g


def spam_death(paso):
    g = lienzo(16, 16)
    _spam_sobre(g, 0)
    return desintegrar(g, paso + 23, 0.2 + paso * 0.25)


def _bug_cuerpo(g):
    # Bicho verde con ojos magenta y antenas.
    circulo(g, 8, 8, 4, "V")
    circulo(g, 8, 8, 3, "v")
    rect(g, 7, 7, 7, 7, "m")
    rect(g, 9, 7, 9, 7, "m")
    linea(g, 6, 4, 5, 2, "G")
    linea(g, 9, 4, 10, 2, "G")


def bug_walk(paso):
    g = lienzo(16, 16)
    _bug_cuerpo(g)
    for i, y in enumerate([7, 8, 9]):
        largo = 2 if (i + paso) % 2 == 0 else 1
        linea(g, 4 - largo, y, 4, y, "G")
        linea(g, 12, y, 12 + largo, y, "G")
    return g


def bug_death(paso):
    g = lienzo(16, 16)
    _bug_cuerpo(g)
    return desintegrar(g, paso + 37, 0.2 + paso * 0.25)


def _ransomware_cuerpo(g, brillo_x):
    # Candado amarillo (élite): cuerpo, argolla gris con brillo móvil y ojo
    # de cerradura negro.
    rect(g, 4, 7, 11, 13, "a")
    rect(g, 5, 8, 10, 9, "n")
    linea(g, 5, 7, 5, 4, "g")
    linea(g, 10, 7, 10, 4, "g")
    linea(g, 5, 4, 10, 4, "g")
    g[4][brillo_x] = "b"
    rect(g, 7, 10, 8, 11, "k")


def ransomware_walk(paso):
    g = lienzo(16, 16)
    _ransomware_cuerpo(g, 5 + (paso % 6))
    return g


def ransomware_death(paso):
    g = lienzo(16, 16)
    _ransomware_cuerpo(g, 7)
    return desintegrar(g, paso + 53, 0.2 + paso * 0.25)


def _kernel_cuerpo(g, paso):
    # Chip corrupto 32x32: cuerpo gris oscuro, pines, núcleo magenta que
    # palpita y grietas de corrupción (claras/obscuras según el frame).
    rect(g, 6, 6, 25, 25, "G")
    rect(g, 8, 8, 23, 23, "p")
    for x in range(9, 23, 3):
        rect(g, x, 3, x, 5, "g")
        rect(g, x, 26, x, 28, "g")
    for y in range(9, 23, 3):
        rect(g, 3, y, 5, y, "g")
        rect(g, 26, y, 28, y, "g")
    circulo(g, 15, 15, 4, "M")
    circulo(g, 15, 15, 2 + (paso % 2), "m")
    circulo(g, 15, 15, 1, "b")
    ch = "r" if paso % 2 == 0 else "R"
    linea(g, 9, 9, 12, 12, ch)
    linea(g, 22, 9, 19, 12, ch)
    linea(g, 9, 22, 12, 19, ch)
    linea(g, 22, 22, 19, 19, ch)
    rect(g, 14, 1, 17, 2, ch)  # glifo de error sobre el chip


def kernel_walk(paso):
    g = lienzo(32, 32)
    _kernel_cuerpo(g, paso)
    return g


def kernel_death(paso):
    g = lienzo(32, 32)
    _kernel_cuerpo(g, paso)
    return desintegrar(g, paso + 31, 0.15 + paso * 0.25)


def proyectil_jefe():
    g = lienzo(8, 8)
    circulo(g, 4, 4, 3, "M")
    circulo(g, 4, 4, 2, "m")
    circulo(g, 4, 4, 1, "b")
    return g


# --- Fase 3 (T8): objetos en el suelo e icono de infección -------------------

def item_backup():
    # Disco verde con cruz blanca: el Backup cura vida.
    g = lienzo(16, 16)
    rect(g, 3, 3, 12, 12, "V")
    rect(g, 4, 4, 11, 11, "v")
    rect(g, 7, 5, 8, 10, "b")  # barra vertical de la cruz
    rect(g, 5, 7, 10, 8, "b")  # barra horizontal de la cruz
    return g


def item_defrag():
    # Platillos concéntricos cian: el Defrag limpia el disco.
    g = lienzo(16, 16)
    anillo(g, 8, 8, 6, 1, "C")
    anillo(g, 8, 8, 3, 1, "c")
    circulo(g, 8, 8, 1, "b")
    return g


def item_formatear():
    # Estallido rojo con rayos: el Formatear daña en área.
    g = lienzo(16, 16)
    circulo(g, 8, 8, 3, "R")
    circulo(g, 8, 8, 2, "r")
    for ang in range(0, 360, 45):
        x0 = int(8 + math.cos(math.radians(ang)) * 4)
        y0 = int(8 + math.sin(math.radians(ang)) * 4)
        x1 = int(8 + math.cos(math.radians(ang)) * 7)
        y1 = int(8 + math.sin(math.radians(ang)) * 7)
        linea(g, x0, y0, x1, y1, "n")
    return g


def icono_infeccion():
    # Virus magenta con púas: medidor de Nivel de infección.
    g = lienzo(16, 16)
    circulo(g, 8, 8, 4, "M")
    circulo(g, 8, 8, 3, "m")
    for ang in range(0, 360, 60):
        x0 = int(8 + math.cos(math.radians(ang)) * 4)
        y0 = int(8 + math.sin(math.radians(ang)) * 4)
        x1 = int(8 + math.cos(math.radians(ang)) * 6)
        y1 = int(8 + math.sin(math.radians(ang)) * 6)
        linea(g, x0, y0, x1, y1, "m")
    rect(g, 6, 7, 6, 7, "k")  # ojos
    rect(g, 9, 7, 9, 7, "k")
    return g


def main():
    sprite("ui/icono_arma_ping.png", icono_ping())
    sprite("ui/icono_arma_firewall.png", icono_firewall())
    sprite("ui/icono_arma_emp.png", icono_emp())
    sprite("ui/icono_arma_scan.png", icono_scan())
    sprite("ui/icono_arma_dron.png", icono_dron())
    sprite("ui/icono_arma_sudo.png", icono_sudo())
    sprite("ui/icono_arma_ping_of_death.png", icono_ping_of_death())
    sprite("ui/icono_arma_great_firewall.png", icono_great_firewall())
    sprite("ui/icono_arma_blackout.png", icono_blackout())
    sprite("ui/icono_arma_deep_scan.png", icono_deep_scan())
    sprite("ui/icono_pasivo_ram.png", icono_ram())
    sprite("ui/icono_pasivo_cpu.png", icono_cpu())
    sprite("ui/icono_pasivo_ssd.png", icono_ssd())
    sprite("ui/icono_pasivo_ventilador.png", icono_ventilador())
    sprite("ui/icono_pasivo_usb.png", icono_usb())
    sprite("ui/icono_pasivo_power.png", icono_power())
    sprite("sprites/proyectil_sudo.png", proyectil_sudo())
    sprite("sprites/proyectil_dron.png", proyectil_dron())
    sprite("sprites/onda_anillo.png", onda_anillo())
    # Fase 3 (T6): enemigos nuevos, élite y jefe Kernel Corrupto.
    for paso in range(4):
        sprite(f"sprites/troyano_walk_{paso}.png", troyano_walk(paso))
        sprite(f"sprites/troyano_death_{paso}.png", troyano_death(paso))
        sprite(f"sprites/popup_walk_{paso}.png", popup_walk(paso))
        sprite(f"sprites/popup_death_{paso}.png", popup_death(paso))
        sprite(f"sprites/spam_walk_{paso}.png", spam_walk(paso))
        sprite(f"sprites/spam_death_{paso}.png", spam_death(paso))
        sprite(f"sprites/bug_walk_{paso}.png", bug_walk(paso))
        sprite(f"sprites/bug_death_{paso}.png", bug_death(paso))
        sprite(f"sprites/ransomware_walk_{paso}.png", ransomware_walk(paso))
        sprite(f"sprites/ransomware_death_{paso}.png", ransomware_death(paso))
        sprite(f"sprites/kernel_corrupto_walk_{paso}.png", kernel_walk(paso))
        sprite(f"sprites/kernel_corrupto_death_{paso}.png", kernel_death(paso))
    sprite("sprites/proyectil_jefe.png", proyectil_jefe())
    # Fase 3 (T8): objetos en el suelo e icono de infección del HUD.
    sprite("sprites/item_backup.png", item_backup())
    sprite("sprites/item_defrag.png", item_defrag())
    sprite("sprites/item_formatear.png", item_formatear())
    # El icono de infección vive en assets/sprites/ (superficie autorizada);
    # el HUD lo referencia desde scenes/hud.tscn.
    sprite("sprites/icono_infeccion.png", icono_infeccion())


if __name__ == "__main__":
    main()
