#!/usr/bin/env python3
"""Genera placeholders .ogg de audio para Cementerio de los Bytes (Fase 2).

Sólo ESCRIBE los archivos que no existen: el audio de la Fase 1 no se toca.
Síntesis simple (onda cuadrada/seno/ruido) a 22050 Hz estéreo, codificado con
ffmpeg (codificador vorbis nativo, -strict -2), igual que los existentes.

Uso: python3 -I tools/gen_audio.py   (desde la raíz del proyecto)
Requiere: ffmpeg en el PATH.
"""
import contextlib
import math
import os
import random
import shutil
import struct
import subprocess
import wave

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SR = 22050


def envolver(amplitud, muestra, i):
    """Envuelve una muestra en [-1, 1] y la serializa a PCM 16 bits."""
    v = muestra * amplitud
    if v > 1.0:
        v = 1.0
    elif v < -1.0:
        v = -1.0
    return struct.pack("<h", int(v * 32767))


def generar_ogg(destino, duracion, sintetizar, semilla=7):
    """Sintetiza mono, duplica a estéreo y codifica a .ogg con ffmpeg."""
    random.seed(semilla)
    n = int(SR * duracion)
    mono = bytearray()
    for i in range(n):
        t = i / SR
        mono += envolver(1.0, sintetizar(t, i), i)
    # Estéreo: ambos canales idénticos (los existentes también lo son).
    stereo = bytearray()
    for i in range(0, len(mono), 2):
        stereo += mono[i:i + 2]
        stereo += mono[i:i + 2]
    tmp = destino + ".tmp.wav"
    try:
        with wave.open(tmp, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(bytes(stereo))
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", tmp,
             "-c:a", "vorbis", "-q:a", "3", "-strict", "-2", destino],
            check=True,
        )
    except (OSError, subprocess.CalledProcessError) as exc:
        raise SystemExit(f"no se pudo codificar {destino}: {exc}") from exc
    finally:
        with contextlib.suppress(OSError):
            os.remove(tmp)
    print(f"generado: {os.path.relpath(destino, RAIZ)}")


def crear(nombre, carpeta, duracion, sintetizar, semilla):
    destino = os.path.join(RAIZ, "assets", "audio", carpeta, nombre + ".ogg")
    if os.path.exists(destino):
        print(f"ya existe (no se toca): assets/audio/{carpeta}/{nombre}.ogg")
        return
    generar_ogg(destino, duracion, sintetizar, semilla)


# --- Recetas de síntesis -------------------------------------------------------

def cuadrada(fases):
    def fn(t, i):
        v = 1.0 if (t * fases[0]) % 1.0 < 0.5 else -1.0
        decaimiento = math.exp(-fases[1] * t)
        return v * decaimiento
    return fn


def sine_sweep(f0, f1, decaimiento):
    def fn(t, i):
        f = f0 + (f1 - f0) * (t / (t + 1.0 / decaimiento))
        return math.sin(2 * math.pi * f * t) * math.exp(-decaimiento * t)
    return fn


def ruido(decaimiento, semilla=3):
    rnd = random.Random(semilla)
    def fn(t, i):
        return rnd.uniform(-1, 1) * math.exp(-decaimiento * t)
    return fn


def mezclar(*fns):
    def fn(t, i):
        total = 0.0
        for f in fns:
            total += f(t, i)
        return total / len(fns)
    return fn


# --- SFX nuevos de Fase 2 (2 variantes cada uno) ------------------------------

def main():
    if shutil.which("ffmpeg") is None:
        raise SystemExit("ffmpeg no encontrado en el PATH")
    sfx = [
        # Barrido bajo de onda cuadrada: el anillo quema.
        ("disparo_firewall_1", 0.20, mezclar(cuadrada((90, 14)), ruido(18))),
        ("disparo_firewall_2", 0.20, mezclar(cuadrada((75, 12)), ruido(15))),
        # Estallido de ruido + seno descendente: la onda EMP.
        ("disparo_emp_1", 0.28, mezclar(ruido(16), sine_sweep(420, 70, 9))),
        ("disparo_emp_2", 0.28, mezclar(ruido(14, 5), sine_sweep(360, 60, 8))),
        # Zap agudo: el rayo de escaneo.
        ("disparo_scan_1", 0.16, sine_sweep(1100, 1900, 22)),
        ("disparo_scan_2", 0.16, sine_sweep(900, 1700, 20)),
        # Blip corto del dron.
        ("disparo_dron_1", 0.09, cuadrada((660, 30))),
        ("disparo_dron_2", 0.09, cuadrada((590, 28))),
        # golpe pesado: sudo strike.
        ("disparo_sudo_1", 0.38, mezclar(sine_sweep(70, 28, 7), ruido(22, 9))),
        ("disparo_sudo_2", 0.38, mezclar(sine_sweep(60, 24, 6), ruido(20, 11))),
        # Arpegio ascendente: evolución.
        ("evoluciona_1", 0.45, sine_sweep(440, 880, 4)),
        ("evoluciona_2", 0.45, sine_sweep(392, 784, 4)),
    ]
    for nombre, duracion, sintetizar in sfx:
        crear(nombre, "sfx", duracion, sintetizar, semilla=hash(nombre) % 1000)
    _main_fase3()
    _main_fase3_t8()


def _main_fase3_t8():
    """Sfx placeholder de Fase 3 (T8): eventos, objetos e infección."""
    sfx = [
        # Alarma de dos tonos: aviso de evento guionizado.
        ("evento_aviso_1", 0.4, mezclar(sine_sweep(520, 880, 6), cuadrada((260, 6)))),
        ("evento_aviso_2", 0.4, mezclar(sine_sweep(466, 784, 6), cuadrada((233, 6)))),
        # Arpegio ascendente suave: el Backup cura.
        ("backup_1", 0.35, sine_sweep(520, 780, 5)),
        ("backup_2", 0.35, sine_sweep(440, 660, 5)),
        # Barrido mecánico: el Defrag limpia el disco.
        ("defrag_1", 0.3, mezclar(cuadrada((140, 10)), ruido(18))),
        ("defrag_2", 0.3, mezclar(cuadrada((120, 9)), ruido(16, 5))),
        # Impacto grave: el Formatear daña en área.
        ("formatear_1", 0.4, mezclar(sine_sweep(120, 40, 8), ruido(20, 7))),
        ("formatear_2", 0.4, mezclar(sine_sweep(100, 34, 7), ruido(18, 13))),
        # Pulso grave y sostenido: aviso de infección alta.
        ("infeccion_1", 0.6, cuadrada((65, 4))),
        ("infeccion_2", 0.6, cuadrada((58, 3.5))),
    ]
    for nombre, duracion, sintetizar in sfx:
        crear(nombre, "sfx", duracion, sintetizar, semilla=hash(nombre) % 1000)


def _main_fase3():
    """Sfx placeholder de Fase 3 (T6): enemigos nuevos y jefe Kernel Corrupto."""
    sfx = [
        # Blip corto ascendente: el popup aparece.
        ("aparicion_popup_1", 0.12, cuadrada((880, 20))),
        ("aparicion_popup_2", 0.12, cuadrada((990, 20))),
        # Estallido medio con descenso: el popup explota al morir.
        ("explota_popup_1", 0.22, mezclar(ruido(14), sine_sweep(500, 120, 12))),
        ("explota_popup_2", 0.22, mezclar(ruido(12, 5), sine_sweep(440, 100, 11))),
        # Boom grave: muere el tanque Troyano (y explosiones del jefe).
        ("explosion_troyano_1", 0.5, mezclar(sine_sweep(110, 30, 6), ruido(16, 7))),
        ("explosion_troyano_2", 0.5, mezclar(sine_sweep(95, 26, 5), ruido(14, 13))),
        # Gruñido grave con ruido: rugido del jefe (fase, muerte, embestida).
        ("rugido_jefe_1", 0.8, mezclar(cuadrada((55, 2)), ruido(6, 17))),
        ("rugido_jefe_2", 0.8, mezclar(cuadrada((48, 2)), ruido(5, 23))),
        # Zap descendente: disparo del jefe.
        ("disparo_jefe_1", 0.14, sine_sweep(1300, 320, 18)),
        ("disparo_jefe_2", 0.14, sine_sweep(1150, 280, 16)),
        # Arpegio brillante: bonus del Ransomware (cripto-bits/cofre).
        ("cripto_bonus_1", 0.35, sine_sweep(660, 1320, 6)),
        ("cripto_bonus_2", 0.35, sine_sweep(587, 1174, 6)),
    ]
    for nombre, duracion, sintetizar in sfx:
        crear(nombre, "sfx", duracion, sintetizar, semilla=hash(nombre) % 1000)


if __name__ == "__main__":
    main()
