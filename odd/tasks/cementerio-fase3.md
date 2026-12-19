# Cementerio de los Bytes — Fase 3: Campaña por etapas, enemigos, eventos y jefe
Proyecto en /Volumes/Externo/survivor. Fase 3 de 6. Estructura elegida por el usuario (FASES.md "Decisión de diseño: campaña por etapas"): 5 etapas ~8-10 min, tabla de oleadas authored, curva fija no adaptativa.

## Specs
- S1: Enemigos nuevos además del Gusano: **Troyano** (tanque lento), **Popup** (aparece/desaparece, bloquea espacio o explota al morir), **Spam** (enjambre rápido, many), **Bug** (errático/zigzag, rápido), **Ransomware** (élite:-resistant, dropa cripto-bits/cofre). Cada uno: silueta y color distintos legibles con 300 en pantalla, animación caminar (≥4 frames) y muerte (desintegración), comportamiento distinto, usa el pooling/spatial grid existentes.
- S2: Jefe final **Kernel Corrupto**: barra de jefe, fases de ataque (≥2), projectiles/patrones, muerte con secuencia propia; minibosses por etapa (Ransomware, enjambre Troyano, Popup gigante/Spam, Bug royal) reutilizando los mismos enemigos con flags de élite.
- S3: Eventos aleatorios guionizados por tabla: **Pantallazo azul** (invierte/altera spawns o pantalla azul breve con efecto), **Lluvia de popups** (lluvia de Popup desde arriba), **Sobrecarga** (oleada rápida de Bug/Spam con aviso). Aviso visual+sonoro (subtítulos), efectos desactivables vía ajustes existentes.
- S4: Objetos en suelo: **Backup** (cura %), **Defrag** (limpia/empuja enemigos cercanos o otorga XP bonus), **Formatear** (daño en área alrededor del jugador). Spawn por oleada/tiempo.
- S5: Maldición **Nivel de infección**: medidor que sube con el tiempo/eventos/muerte de élites y penaliza (p.ej. más spawns o menos XP); visible en HUD; se resetea por etapa.
- S6: **StageData** (Resource .tres) por etapa: nombre, mapa/tileset, tabla de oleadas (tramos de minuto: roster, densidad mínima, intervalo spawn, eventos guionizados, miniboss/jefe), multiplicador de stats de enemigo, duración. 5 etapas: Placa Base, Disco Duro, Nube, Placa Base sector corrupto, Núcleo del Sistema (Kernel Corrupto).
- S7: Spawner lee StageData (sustituye oleadas hardcoded); dificultad por etapa = multiplicador + roster.
- S8: Flujo completo: menú mínimo → selección de etapa (desbloqueo progresivo, guardado en SaveManager) → partida → victoria (jefe/miniboss muerto o tiempo) / derrota → pantalla de resultados con estadísticas → siguiente etapa o reintento.
- S9: Sprites placeholder pixel art coherentes con paleta (generados, documentados en ASSETS.md); sfx placeholder nuevos documentados en AUDIO.md; textos tr() es/en.
- S10: Rendimiento: 300+ enemigos con los 6 tipos + jefe en móvil; pooling extendido a todos los enemigos y proyectiles de jefe; check headless con partida de etapa completa verde.

## Tasks
- T6 (S1, S2, S9-parcial): enemigos, élites y jefe. Route: gentle-ai-worker. Commit: pendiente. Estado: hecho y verificado (spot-check orquestador CHECK OK; EnemyBase + 5 enemigos + Kernel Corrupto 3 fases + test_arena).
- T7 (S6, S7, S8, S9): StageData, spawner por tabla, 5 etapas, flujo y resultados. Depende de T6. Route: gentle-ai-worker. Commit: pendiente. Estado: hecho y verificado (spot-check CHECK OK; menú→selección→partida→resultados, barra de jefe, cripto-bits; basura placa_corrupta.tres eliminada en T8).
- T8 (S3, S4, S5, S10): eventos, objetos, infección y rendimiento. Depende de T7. Route: gentle-ai-worker. Commit: pendiente. Estado: hecho y verificado (spot-check 2/2 CHECK OK; ~145 FPS headless con 320/320 enemigos). Regla de infección: sube +0.05/s, +8/evento, +5/muerte élite; baja con Backup(-20)/Defrag(-10); penaliza solo con +spawn rate (hasta +50 %). Pendiente manual en ventana real: legibilidad del glitch y pulso de objetos.

## Log
L1: brief original (cementerio-fase1.md).
L2: decisión campaña por etapas (FASES.md + cementerio-diseno).
L3: usuario confirma "Sí, arranca Fase 3".
