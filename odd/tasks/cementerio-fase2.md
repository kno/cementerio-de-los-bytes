# Cementerio de los Bytes — Fase 2 (Godot 4.8, GDScript)
Proyecto en /Volumes/Externo/survivor. Fase 2 de 6 (ver FASES.md). El brief completo original está en odd/tasks/cementerio-fase1.md (Log L1). Fases 1 hecha; 3-6 NO se tocan.

## Specs
- S1: Subida de nivel con panel "Actualización disponible" (estética ventana de sistema retro): ofrece exactamente 3 opciones de mejora (arma nueva o subida de arma/pasivo existente, o pasivo nuevo), con tarjetas que entran escalonadas (Tween). Botones: Reintentar (nuevas 3 opciones), Poner en cuarentena (excluye esa opción de sorteos futuros de esta partida), Omitir (sube nivel sin mejora). El juego se pausa mientras el panel está abierto.
- S2: Armas con 5 niveles de dato en Resources (.tres con WeaponData): Ping.exe (hecha), Firewall.dll (anillo/daño alrededor), Pulso EMP (onda expansiva que aturde/daña en área), Scan_Beam (rayo/beam continuo o ráfaga al enemigo más lejano/cercano), Antivirus_Drone (dron orbital que dispara), Sudo_Strike (strike direccional potente con enfriamiento). Cada arma: daño, cadencia, proyectiles, penetración, velocidad, radio/forma según aplique, crítico; 5 niveles con escalamiento y nombre/cambio de aspecto por nivel.
- S3: Pasivos (Resources): RAM extra (+vida máx), CPU Overclock (+cadencia/velocidad de proyectil), SSD (+radio de recogida/imán), Ventilador (+proyectiles o reducción de enfriamiento), Cable USB (+proyectiles/penetración), Fuente de poder (+daño). Con nivel (p.ej. 5) y efecto acumulativo aplicado a las estadísticas del jugador/armas.
- S4: Evoluciones (Resources): Ping_of_Death (Ping.exe + Fuente de poder), Great_Firewall (Firewall.dll + RAM extra), Blackout (Pulso EMP + Ventilador), Deep_Scan (Scan_Beam + SSD). Al alcanzar arma y pasivo requeridos en nivel máximo, la siguiente subida de nivel ofrece la evolución en vez de opciones normales; evolución reemplaza al arma base.
- S5: Pooling extendido: proyectiles de todas las armas y partÍCulas usan pool (pool_nodos existente o MultiMesh para grandes volúmenes); la rejilla espacial se usa para todas las consultas arma↔enemigo; sin instantiate/free en caliente; sin asignaciones por frame en bucles calientes.
- S6: HUD con iconos de armas y pasivos con nivel; números de daño para todos los tipos; sfx de disparo por arma (nombres nuevos documentados en AUDIO.md con placeholders generados si no existen).
- S7: Reglas de sorteo deterministas por semilla guardada en GameState (para Reintentar y pruebas): 3 opciones distintas, sin duplicados, respetando cuarentena.
- S8: Todo texto con tr() es/en.

## Tasks
- T3 (S1-S7): todo el gameplay de Fase 2 (unidades relacionadas, mismo writer). Route: gentle-ai-worker. Commit: pendiente. Estado: hecho y verificado (orquestador, 2026-06). Hallazgo del spot-check: simulación del check no determinista (~1/3 fallos "arsenal sin pasivos"); corregido sembrando los RNG del mundo desde la semilla de partida (grupo "mundo"); check GREEN 3/3 orquestador, 10/10 worker con semilla fija.

## Log
L1: brief original (ver cementerio-fase1.md).
L2: Fase 2 autorizada por el usuario ("vamos con la siguiente fase"); además pidió documentar todas las fases (hecho en FASES.md).
