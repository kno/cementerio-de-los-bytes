#!/usr/bin/env python3
"""Genera los tilesets placeholder de las etapas de la campaña (T7, S9).

Tilesets de 32x32 px en la paleta fija (resources/palette.gd), oscuros y
sutiles para que los enemigos (300+ en pantalla) sigan siendo legibles:
  - disco_duro.png: sectores/platos con brazos actuadores (Disco Duro).
  - nube.png:       nodos/conexiones de centro de datos (Nube).
  - nucleo.png:     trazado de circuito con núcleo central (Núcleo del Sistema).
Placa Base (placa_base.png) ya existía de la Fase 1; el sector corrupto
reutiliza ese tileset (variación por dificultad, no por arte).

A diferencia de gen_sprites.py (que sólo escribe archivos ausentes), este
script REESCRIBE sus tres archivos al regenerar: son artefactos 100 %
generados por esta herramienta.

Uso: python3 -I tools/gen_tilesets.py   (desde la raíz del proyecto)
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

TAM = 32  # cada tile es 32x32


def lienzo(w=TAM, h=TAM):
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
    r_min = (r - grosor / 2) ** 2
    r_max = (r + grosor / 2) ** 2
    for y in range(max(0, cy - r - grosor), min(h, cy + r + grosor + 1)):
        for x in range(max(0, cx - r - grosor), min(w, cx + r + grosor + 1)):
            d2 = (x - cx) ** 2 + (y - cy) ** 2
            if r_min <= d2 <= r_max and 0 <= x < w and 0 <= y < h:
                g[y][x] = ch


def arco(g, cx, cy, r, grosor, a0, a1, ch):
    """Arco de a0 a a1 radianes (radio r, grosor en px)."""
    pasos = max(8, int(abs(a1 - a0) * r * 3))
    for i in range(pasos + 1):
        a = a0 + (a1 - a0) * i / pasos
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r
        circulo(g, int(round(x)), int(round(y)), grosor // 2 or 1, ch)


def linea(g, x0, y0, x1, y1, ch):
    pasos = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(pasos + 1):
        x = int(round(x0 + (x1 - x0) * i / pasos))
        y = int(round(y0 + (y1 - y0) * i / pasos))
        if 0 <= x < len(g[0]) and 0 <= y < len(g):
            g[y][x] = ch


def ruido(g, semilla, densidad, ch):
    """Punteado sutil determinista (LCG), para textura de fondo."""
    h, w = len(g), len(g[0])
    s = semilla
    for y in range(h):
        for x in range(w):
            s = (s * 1103515245 + 12345) & 0x7FFFFFFF
            if (s % 1000) < densidad:
                g[y][x] = ch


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


def tile(ruta, g):
    destino = os.path.join(RAIZ, "assets", ruta)
    escribir_png(destino, g)
    print("generado: assets/" + ruta)


# --- Disco Duro: sectores del plato + brazo actuador -------------------------

def disco_duro():
    g = lienzo()
    ruido(g, 7, 30, "p")
    # Platos concéntricos (arcos sutiles) con el motor fuera del tile.
    anillo(g, 16, 16, 13, 1, "G")
    anillo(g, 16, 16, 8, 1, "G")
    arco(g, 16, 16, 13, 1, math.radians(-40), math.radians(30), "g")
    arco(g, 16, 16, 8, 1, math.radians(120), math.radians(200), "C")
    # Eje central.
    circulo(g, 16, 16, 2, "G")
    circulo(g, 16, 16, 1, "c")
    # Líneas de sector (hacia los bordes, para que el mosaico encaje).
    linea(g, 16, 0, 16, 4, "G")
    linea(g, 16, 28, 16, 31, "G")
    linea(g, 0, 16, 4, 16, "G")
    linea(g, 28, 16, 31, 16, "G")
    # Brazo actuador diagonal + cabezal de lectura.
    linea(g, 2, 30, 12, 20, "G")
    rect(g, 11, 18, 13, 20, "g")
    circulo(g, 12, 19, 0 + 1, "c")
    # LED de actividad.
    rect(g, 29, 2, 30, 3, "v")
    return g


# --- Nube: nodos de centro de datos + conexiones ------------------------------

def nube():
    g = lienzo()
    ruido(g, 13, 24, "p")
    # Rack/nodo central (rectángulo con ranuras).
    rect(g, 10, 10, 21, 21, "G")
    rect(g, 11, 11, 20, 20, "f")
    for y in (12, 15, 18):
        rect(g, 12, y, 19, y, "C")
    rect(g, 18, 12, 19, 12, "c")
    rect(g, 18, 18, 19, 18, "v")
    # Conexiones hacia los bordes (continuidad entre teselas).
    linea(g, 0, 16, 9, 16, "G")
    linea(g, 22, 16, 31, 16, "G")
    linea(g, 16, 0, 16, 9, "G")
    linea(g, 16, 22, 16, 31, "G")
    # Paquetes en las conexiones.
    rect(g, 4, 15, 5, 16, "c")
    rect(g, 26, 15, 27, 16, "c")
    rect(g, 15, 26, 16, 27, "C")
    # Nodos auxiliares en las esquinas.
    for (x, y) in ((3, 3), (28, 3), (3, 28), (28, 28)):
        circulo(g, x, y, 1, "C")
        circulo(g, x, y, 0, "c")
    return g


# --- Núcleo del Sistema: circuito con núcleo magenta --------------------------

def nucleo():
    g = lienzo()
    ruido(g, 29, 20, "p")
    # Núcleo central (rombo con brillo).
    for d in range(5):
        linea(g, 16 - d, 11 + d, 16 + d, 11 + d, "M" if d > 2 else "m")
    rect(g, 14, 14, 18, 18, "M")
    rect(g, 15, 15, 17, 17, "m")
    rect(g, 16, 16, 16, 16, "b")
    # Trazados de circuito ortogonales hacia los bordes.
    ruta = [
        [(16, 10), (16, 6), (8, 6), (8, 0)],
        [(16, 22), (16, 26), (24, 26), (24, 31)],
        [(10, 16), (6, 16), (6, 24), (0, 24)],
        [(22, 16), (26, 16), (26, 8), (31, 8)],
    ]
    for trazado in ruta:
        for (x0, y0), (x1, y1) in zip(trazado, trazado[1:], strict=False):
            linea(g, x0, y0, x1, y1, "C")
    # Vías de datos en las esquinas.
    linea(g, 0, 4, 6, 4, "M")
    linea(g, 25, 27, 31, 27, "M")
    # Pads dorados (contactos).
    for (x, y) in ((8, 6), (24, 26), (6, 24), (26, 8)):
        rect(g, x, y, x + 1, y + 1, "a")
    return g


def main():
    tile("tilesets/disco_duro.png", disco_duro())
    tile("tilesets/nube.png", nube())
    tile("tilesets/nucleo.png", nucleo())


if __name__ == "__main__":
    main()
