# Cementerio de los Bytes — Plan de fases

> Juego: survivor-like / bullet heaven (estilo Vampire Survivors) en Godot 4.x (GDScript), multipantalla Web/Android/iOS.
> Raíz del proyecto: `/Volumes/Externo/survivor`. Cada fase se entrega, se verifica y se espera confirmación del usuario antes de pasar a la siguiente.

## Estado global

| Fase | Nombre | Estado |
| --- | --- | --- |
| 1 | Núcleo jugable | ✅ Completada y verificada |
| 2 | Progresión, armas, pasivos y pooling | ✅ Completada y verificada |
| 3 | Enemigos, élites, eventos, jefe y flujo completo | ✅ Completada (T6-T8, verificación headless) |
| 4 | Meta-progresión, guardado, personajes, mapas y logros | ⬜ Pendiente |
| 5 | Pulido visual, partículas, música adaptativa y mezcla | ⬜ Pendiente |
| 6 | Accesibilidad, localización, pruebas móviles y exportación | ⬜ Pendiente |

---

## Fase 1 — Núcleo jugable ✅

**Objetivo:** que el juego abra, se mueva, dispare y muera enemigos; base sólida sobre la que crece todo lo demás.

**Entregado:**
- Proyecto Godot 4.8, renderizador Compatibility, viewport 320x180, escalado entero, filtro nearest, `canvas_items` + `expand`, orientación vertical/horizontal. **(La orientación final es vertical portrait 180x320; ver "Orientación" en Notas de proceso.)**
- Paleta fija de 16 colores (recurso `resources/palette.tres`); Theme global `main_theme.tres` (botones en 5 estados, paneles, barras, tooltips); fuentes VT323 e Inter (OFL).
- Autoloads: `Platform` (detección de plataforma), `SaveManager` (guardado `user://`), `GameState`, `AudioManager`, `UIManager`.
- `AudioManager`: buses Master/Música/SFX/UI, volúmenes guardados, `play_sfx` con cambio de tono, varias variantes por sonido, límite de voces y prioridad, crossfade de música, ducking.
- Audio placeholder `.ogg` (30 archivos) generado por sintetizador: 3 capas de música, menú, 6 SFX con 3 variantes y 4 sonidos de UI.
- Sprites provisionales en pixel art coherente con la paleta: jugador (idle/run/hurt, 4 frames cada una), Gusano (walk/muerte, 4 frames), proyectil, gema, tile de Placa Base, iconos.
- Jugador SENTINEL.exe (CharacterBody2D) con animaciones, invulnerabilidad breve y efecto de daño desactivable.
- Entrada unificada: WASD/flechas, mando y joystick táctil flotante (solo táctil, ≥48 px).
- Gusano con object pooling (pool fijo 320, sin instanciar/liberar en caliente), IA de persecución, daño por contacto, muerte con desintegración, spawner por oleadas fuera de cámara y dificultad creciente; rejilla espacial propia.
- Ping.exe (recurso `WeaponData`) con auto-apuntado, estela/brillo y crítico.
- Gemas de XP con imán, encadenado que sube el tono, curva de XP y señal `level_up`.
- HUD: vida, XP, barra de escaneo (0→100 % en 15 min), bajas; textos vía `tr()` y zonas seguras.
- Escena principal `main.tscn` (fondo TileMap Placa Base, bucle, victoria/derrota básica).
- Documentación: `README.md`, `ASSETS.md`, `AUDIO.md`, `CREDITS.md`.

**Verificación (headless):** `tools/check_project.gd` → `CHECK OK` (exit 0). Simulación de 900 s de juego: escaneo 100 %, ~154 bajas, nivel 7, pool máx 320/320, ~145 FPS con ≥250 enemigos. `--quit-after 300` y `--import` sin errores.

**Pendiente manual:** joystick táctil y audio real no probados en dispositivo (headless no tiene touch ni driver de audio).

---

## Fase 2 — Progresión, armas, pasivos y pooling

**Objetivo:** el bucle de mejora tipo Vampire Survivors y el arsenal completo.

**Entregado:**
- Subida de nivel con panel "Actualización disponible": 3 opciones aleatorias, botones **Reintentar**, **Poner en cuarentena** (excluye del sorteo) y **Omitir**; tarjetas que entran escalonadas con Tween.
- Armas completas con 5 niveles de dato en `Resource`: **Ping.exe**, **Firewall.dll**, **Pulso EMP**, **Scan_Beam**, **Antivirus_Drone**, **Sudo_Strike**.
- Pasivos: **RAM extra**, **CPU Overclock**, **SSD**, **Ventilador**, **Cable USB**, **Fuente de poder** (modifican estadísticas del jugador y de las armas).
- Evoluciones: **Ping_of_Death**, **Great_Firewall**, **Blackout**, **Deep_Scan** (arma+pasivo a nivel máximo).
- Pooling extendido a proyectiles y partículas; rejilla espacial usada por todas las armas; revisión de rendimiento (sin asignaciones en el bucle, `MultiMesh`/nodos ligeros donde aplique).
- Números de daño para todos los tipos de arma; feedback de impacto unificado.

**Criterios de aceptación:** partida de 15 min jugable con varias armas y pasivos sin caída de FPS; subida de nivel siempre ofrece 3 opciones y respeta cuarentena/omitir; los datos de armas viven en Resources, no en código.

**Estado:** completada y verificada por el orquestador 2026-06: `check_project.gd` GREEN estable (spot-check 3/3; worker 10/10 con semilla fija 12345 en la simulación; los RNG del mundo se siembran desde la semilla de partida vía grupo "mundo", el juego real sigue randomizando). Pendiente manual en ventana real: orden visual de las tarjetas del panel y táctil/audio.

---

## Fase 3 — Enemigos, élites, eventos, jefe y flujo completo

**Objetivo:** el catálogo de enemigos, los eventos aleatorios y el jefe final, con el bucle completo de partida.

**Entregado:**
- Enemigos: **Gusano** (ya hecho), **Troyano**, **Popup**, **Spam**, **Bug**, **Ransomware** (élite). Cada uno con silueta y color propios, animación de caminar y muerte, y comportamiento distinto (enjambre, proyectil, explosivo, etc.).
- Élites con variantes y recompensas (cripto-bits, cofres).
- Eventos aleatorios: **Pantallazo azul**, **Lluvia de popups**, **Sobrecarga**, con aviso y efecto en pantalla.
- Objetos en el suelo: **Backup** (cura), **Defrag** (limpia), **Formatear** (daño en área).
- Maldición: **Nivel de infección** (medidor que sube con el tiempo/eventos y penaliza).
- Jefe final **Kernel Corrupto** con fases de ataque, barra de jefe y victoria al derrotarlo.
- Flujo completo: splash → menú → selección (provisional) → partida → victoria/derrota con estadísticas → reintento.

**Criterios de aceptación:** los 6 enemigos + jefe aparecen en la partida con comportamiento distinto; los 3 eventos se disparan; el jefe se puede derrotar y termina la partida; el flujo entra y sale de la partida sin errores.

**Estado (T6 + T7 + T8 hechos; verificación headless verde):**
- **T6 (S1/S2/S9-parcial) — hecho:** los 6 enemigos con API común (`EnemyBase.reset/morir/recibir_dano/...`), élites (vida x8, daño x1.5, escala 1.5x, brillo) y jefe Kernel Corrupto (1500 vida, 3 fases, barra vía señales, pool interno de proyectiles). Arena de desarrollo `scenes/enemies/test_arena.tscn` (no conectada a main).
- **T7 (S6/S7/S8/S9) — hecho:** `StageData` (Resource) con 5 etapas en `resources/stages/*.tres` (tabla de oleadas authored por tramos de minuto: roster con pesos, densidad mínima, intervalo, eventos (vacíos hasta T8), miniboss; jefe Kernel Corrupto en núcleo al minuto 7; duración 540-600 s; multiplicadores de stats por etapa). Spawner reescrito: lee la tabla activa (sustituye la lógica hardcoded), lotes por peso, densidad mínima, miniboss/jefe programados, pools por tipo (`PoolsEnemigos`, 320 nodos fijos cubriendo los 6 tipos). Flujo completo: `scenes/ui/menu.tscn` → `scenes/ui/seleccion_etapa.tscn` (desbloqueo progresivo + mejor resultado en SaveManager) → `main.tscn` (recibe etapa; fondo TileMap + parallax por etapa) → `scenes/ui/resultados.tscn` (estadísticas y siguiente/reintentar/menú). Barra de jefe/miniboss en el HUD (rótulo élite). Cripto-bits acumulados por partida y guardados (`cripto_bits` en SaveManager; la tienda es fase 4). Tilesets placeholder Disco Duro/Nube/Núcleo (`tools/gen_tilesets.py`); textos es/en nuevos.
- **T8 (S3/S4/S5/S10) — hecho:** Eventos guionizados por tabla (`scripts/events/`: `evento_base.gd` con API común `iniciar(duracion)`/`activo`/señal `finalizado(clave)`; **Pantallazo azul** = pantalla azul con glitch + todos los enemigos activos congelados 2 s + spawn reducido a la mitad mientras está activo; **Lluvia de popups** = Popups que caen desde arriba de la cámara durante 8 s; **Sobrecarga** = dos tandas rápidas de Bug/Spam). El spawner programa los eventos del tramo activo (una vez por tramo, segundo determinista con el rng sembrado, enfriamiento global 45 s) y emite `evento_aviso`: main.gd muestra banner accesible en el HUD + sfx + ducking de música; los efectos visuales se desactivan con el ajuste existente `efectos_visual`. Objetos en el suelo (`scripts/systems/objetos.gd`): **Backup** (cura 30 % de la vida máxima, infección -20), **Defrag** (daña 20 y aturde 2 s en radio 90, infección -10), **Formatear** (daño 35 en radio 55); aparecen cerca del jugador cada 60-90 s (máx. 3), recogida al tocar, pulso de escala/brillo y sfx propios. **Nivel de infección** (0-100 en `GameState.infeccion`): sube con el tiempo de etapa (+0.05/s), los eventos (+8) y la muerte de élites (+5); la penalización proporcional elegida es de ritmo de spawn (el spawner divide su intervalo por `1 + infección/200`, hasta +50 % a infección 100; sin penalización de XP — ver notas de proceso); baja con Backup/Defrag; se resetea al empezar cada etapa; barra propia con icono de virus en el HUD (color por tramos + sfx de aviso al cruzar 70). Rendimiento (S10): verificación headless con StageData de prueba (densidad mínima 300): población 320/320 (tope de pools), los 6 tipos + jefe, sub-pools sin crecer y ~145 FPS observados; simulación de etapa completa de núcleo (con jefe) verde.

---

## Fase 4 — Meta-progresión, guardado, personajes, mapas y logros

**Objetivo:** lo que persiste entre partidas.

**Entregado:**
- Cripto-bits como moneda; **Panel de Control** (tienda) para mejoras permanentes.
- **Mejoras persistentes del personaje y del arsenal** (pedido del usuario): entre partidas se podrá mejorar estadísticas/base del personaje (vida, velocidad, imán…), y desbloquear/mejorar armas y pasivos (p. ej. empezar con arma extra, niveles iniciales, ranuras adicionales). Las mejoras de tienda se aplican al inicio de cada partida sobre los datos de Resources, sin tocar el balance de fase 2-3.
- Personajes jugables: **SENTINEL.exe**, **Root_Admin**, **Honeypot** (estadísticas y aspecto propios).
- Mapas: **Placa Base**, **Disco Duro**, **Nube**, con tilesets, parallax y elementos animados de fondo.
- Logros con seguimiento y pantalla de logros.
- Guardado robusto en `user://`: ajustes, desbloqueos, estadísticas y progreso de tienda; migración de versión de guardado.

**Criterios de aceptación:** los desbloqueados y mejoras se conservan tras cerrar el juego; cada personaje y mapa se puede elegir y cambia la partida; los logros se completan y se ven en su pantalla.

---

## Fase 5 — Pulido visual, partículas, música adaptativa y mezcla

**Objetivo:** que se vea y suene profesional.

**Entregado:**
- Animaciones de UI con Tween: transiciones fade/glitch entre pantallas, botones con rebote y brillo, contadores que suben, barras que se llenan suavemente.
- Partículas: `GPUParticles2D` en PC/web, `CPUParticles2D` en móvil; estelas, impactos, muerte, recogida.
- Efectos de pantalla: glitch/aberración cromática al recibir daño, scanlines opcionales, temblor de pantalla, hit-stop breve (todo desactivable en Opciones).
- Música adaptativa en 3 capas según % de escaneo; pista intensa de jefe; jingles de victoria/derrota; fundidos cruzados.
- Mezcla: normalización de volúmenes, ducking en eventos, límite de voces respetado con 300+ enemigos.
- Fondo con parallax sutil y elementos animados (datos que fluyen, LEDs parpadeantes).

**Criterios de aceptación:** a 300 enemigos la música no se satura ni se recorta; los efectos se pueden desactivar; las transiciones de UI se sienten suaves.

---

## Fase 6 — Accesibilidad, localización, pruebas móviles y exportación

**Objetivo:** llegar a Web, Android e iOS y cumplir accesibilidad.

**Entregado:**
- Accesibilidad: tamaño de texto ajustable, modo daltónico (formas/iconos además de color), navegación completa con mando/teclado, subtítulos de eventos importantes.
- Localización completa español/inglés vía `TranslationServer` (todos los textos externos).
- Pruebas de rendimiento en móvil de gama media (objetivo 60 FPS con 300+ enemigos) y perfilado.
- Exportación **Web (HTML5)** sin threads, **Android (APK/AAB** con keystore) e **iOS (proyecto Xcode**, requiere Mac y cuenta de Apple Developer).
- `README.md` con los pasos de exportación; revisión final de `ASSETS.md`, `AUDIO.md`, `CREDITS.md`.

**Criterios de aceptación:** el juego se exporta y arranca en los tres destinos; los textos conmutan de idioma; el modo daltónico y el tamaño de texto funcionan; se alcanza el objetivo de FPS en móvil de gama media.

---

## Decisión de diseño: UI Kit v2 "SENTINEL.EXE" (adoptado por el usuario, T1)

El usuario entregó el PDF "SENTINEL.EXE – Diseño de juego" (4 páginas; imágenes extraídas en `/tmp/sentinel_imgs/img-000..003.png`). El kit v2 **aprueba una dirección única de terminal retro 1994 y sustituye la elección entre los 3 artboards de `design/cementerio-grafico/`** (decisión queda cerrada; no se elige artboard). T1 (`odd/tasks/cementerio-uikit-v2.md`, S1-S3) implementa los fundamentos:

- **Paleta (S1)** con significado fijo: FONDO #070A12, PANEL #0C1424, LÍNEA #1E2B45, TEXTO #E6EEFF, SISTEMA #3DE0FF (cian), VIDA #7CFF5B (verde), ALERTA #FFC933 (amarillo), INFECCIÓN #FF3EC8 (magenta), CRÍTICO #FF4D5E (rojo). Regla del kit documentada en `resources/palette.gd`: un significado por color; ≤2 acentos por pantalla fuera del campo de juego. Alias de compatibilidad sin significado propio: blanco/gris→texto, gris_oscuro/cian_oscuro→linea, naranja→alerta (lo usa `scripts/enemies/spam.gd`, fuera del alcance de T1). `resources/palette.tres` mantiene 16 colores (límite).
- **Fuentes (S2)**: Press Start 2P (titulares/cifras, mayúsculas 12-36 px) e IBM Plex Mono (consola/etiquetas, cuerpo 13 px), ambas OFL descargadas a `assets/fonts/` con sus licencias; Theme global regenerado (variación `Titulo`, IBM Plex Mono por defecto).
- **Componentes (S3)**: botones primario/secundario (variaciones `BotonPrimario`/`BotonSecundario`) con hover/pressed/disabled/focus y táctil ≥44 px; paneles #0C1424 con borde #1E2B45 biselado de píxel (bordes duros de 1 px, sin antialiasing); barra segmentada reutilizable `scripts/ui/barra_segmentada.gd` (segmento 12 px, hueco 3 px); tooltips sobre fondo con borde de sistema. Números de daño con los colores del kit: crítico #FF4D5E, normal #E6EEFF, curación #7CFF5B (Press Start 2P). La barra de infección del HUD usa magenta (INFECCIÓN), un significado por color.

Verificación T1: `tools/check_project.gd` ampliado (hex exactos del kit, fuentes y licencias presentes, botones ≥44 px medidos, sin hex viejos sueltos en scripts/ui y escenas UI, colores de los números de daño); `--import`, `--quit-after 300` y check completo verdes.

## Mapa de pantallas UI (dónde se crea cada una)

Todas las pantallas viven en `scenes/ui/*.tscn` con su script en `scripts/ui/*.gd`, comparten el Theme global y se navegan desde `UIManager` (autoload) con transiciones fade/glitch. El HUD de partida (`scenes/hud.tscn`) es la única excepción: vive dentro de la escena de juego.

| Pantalla | Escena / script | Fase |
| --- | --- | --- |
| Splash / logo | `scenes/boot.tscn` | 1 (provisional) → definitiva en 5 |
| Menú principal | `scenes/ui/menu.tscn` | 3 ✅ (T7) |
| Selección de personaje | `scenes/ui/seleccion_personaje.tscn` | 4 |
| Selección de etapa | `scenes/ui/seleccion_etapa.tscn` | 3 ✅ (T7; la de personaje/mapa completa es 4) |
| Panel de Control (tienda) | `scenes/ui/panel_control.tscn` | 4 |
| Logros | `scenes/ui/logros.tscn` | 4 |
| Opciones (audio, video, accesibilidad) | `scenes/ui/opciones.tscn` | 6 (esqueleto de audio en 1; sliders completos en 6) |
| Pausa | `scenes/ui/pausa.tscn` | 3 |
| Subida de nivel (Actualización disponible) | `scenes/level_up_panel.tscn` | 2 ✅ |
| Cofre | `scenes/ui/cofre.tscn` | 3 |
| Resultados (victoria/derrota) | `scenes/ui/resultados.tscn` | 3 ✅ (T7, con estadísticas) |
| Créditos | `scenes/ui/creditos.tscn` | 6 |

## Decisión de diseño: campaña por etapas (elegida por el usuario, 2026-06)

Estructura estilo Vampire Survivors (investigación: run = etapa + reloj; tabla de oleadas fija guionizada por minuto, sin director adaptativo; la dificultad entre etapas sube por tabla authored + multiplicador de stats):

- **5 etapas** de duración fija (~8-10 min cada una), jugables en orden; al superar una se desbloquea la siguiente:
  1. **Placa Base** — miniboss: Ransomware (élite).
  2. **Disco Duro** — miniboss: enjambre élite de Troyanos.
  3. **Nube** — miniboss: Popup gigante / enjambre de Spam.
  4. **Placa Base: sector corrupto** (variación más difícil del mapa 1) — miniboss: Bug royal.
  5. **Núcleo del Sistema** — jefe final: **Kernel Corrupto**.
- Cada etapa tiene su **tabla de oleadas** (Resource: `StageData` .tres): tipos de enemigo por tramo de minutos, densidad mínima, intervalo de spawn, eventos guionizados y mini-jefe/jefe del minuto final.
- **Dificultad por etapa**: multiplicador de stats de enemigo (vida/velocidad/daño) + roster nuevo por etapa; curva authored, no adaptativa (consenso del género).
- **Progresión del jugador**: los niveles del jugador (armas/pasivos/evoluciones) son por run; lo persiste la meta (cripto-bits, Panel de Control, logros, desbloqueos de etapa).
- **Maps**: los 3 escenarios del brief (Placa Base, Disco Duro, Nube) son las etapas 1-3; las etapas 4-5 reutilizan/expanden escenarios (sector corrupto + nuevo Núcleo) para no duplicar alcance de arte.
- **Modo infinito**: descartado por ahora (la opción C no fue elegida); el post-campaña puede añadirse después sin cambiar esta estructura.

**Impacto en fases**: Fase 3 pasa a incluir `StageData`, las 5 etapas con sus tablas de oleadas, minibosses y jefe; Fase 4 (selección de mapa) se convierte en selección de etapa con desbloqueo progresivo.

## Notas de proceso

- **T8 — eventos, objetos, infección y rendimiento (2026-06):** Los 3 eventos guionizados viven en `scripts/events/` con la API común pedida (`iniciar(duracion)`, getter `activo`, señal `finalizado(clave)`); el spawner los programa según la clave `eventos` de cada tramo de la StageData (las 5 etapas se regeneraron con `tools/gen_stages.gd` incluyendo eventos desde el tramo 2; `StageData.EVENTOS_VALIDOS` valida las claves). Pantallazo azul respeta `efectos_visual` (el efecto mecánico —congelar 2 s vía `aturdir` y spawn ×2— se mantiene siempre) y es reversible. Los objetos (`scripts/systems/objetos.gd`) usan pool pre-instanciado y semilla de partida (grupo "mundo"); su regla de infección elegida: Backup -20 y Defrag -10 (los "objetos concretos" del brief); Formatear no la afecta. **Regla de infección elegida (documentada)**: sube +0.05/s de etapa, +8 por evento y +5 por muerte de élite; baja con Backup (-20) y Defrag (-10); penaliza con **más spawns** (intervalo ÷ `1 + infección/200`, hasta +50 % a 100) y **sin penalización de XP**: se probó también -XP proporcional, pero el umbral "nivel ≥ 5" de la simulación del check ya era sensible al pacing headless (5-6 según ejecución, ver T7) y cualquier recorte de XP volcaba las ejecuciones límite a nivel 4 (observado en 2 de 6 ejecuciones); la penalización de spawn es robusta (más enemigos → más bajas → la curva de niveles se mantiene o mejora) y el brief permite "+spawn rate y/o -XP". **Rendimiento (S10)**: la simulación headless no alcanza 300 activos con las tablas reales (pacing), así que la densidad se fuerza con una StageData de prueba en `tools/check_project.gd` (`densidad_min` 300, los 6 tipos en el roster y jefe al minuto 2): población 320/320, sub-pools constantes, ~145 FPS con ≥300 enemigos (proxy headless; el objetivo de 60 FPS en móvil de gama media se verifica en Fase 6). También nueva: simulación de etapa completa de **núcleo** con jefe (600 s, victoria por jefe o escaneo) verde. Se borró `resources/stages/placa_corrupta.tres` (artefacto basura de T7 con nombre equivocado; ningún código lo carga; los 5 .tres válidos son placa_base, disco_duro, nube, placa_base_corrupta y nucleo). Verificación: `--import`, `--quit-after 300` y check completo sin errores; check 4/4 ejecuciones estables (nivel 5-6 en la simulación de placa_base). Pendiente manual en ventana real: legibilidad del glitch del Pantallazo y del pulso de los objetos.
- **T7 — campaña por etapas, spawner por tabla y flujo completo (2026-06):** `StageData` como Resource con 5 .tres generados por `tools/gen_stages.gd` (tabla authored, curva fija). El spawner sustituye la oleada hardcoded de la Fase 1: tramo por minuto del reloj, roster con pesos y lotes, densidad mínima, flags de élite y miniboss/jefe programados; los pools por tipo (`PoolsEnemigos`) cubren los 6 enemigos con 320 nodos fijos (sin instantiate en caliente; el jefe es instancia única por partida). `main.tscn` pasa a ser la entrada de la campaña: flujo menú → selección → partida → resultados dentro de la misma escena (capa `Flujo`), con recarga de escena para reintento/siguiente etapa y `GameState.etapa_solicitada` como paso de estado. Duración de partida pasa a ser por etapa (`GameState.duracion_partida`, la fija la StageData). SaveManager añade cripto-bits, `etapa_desbloqueada[5]` y mejor resultado por etapa (todo persiste en user://save.json). Verificación headless: `check_project.gd` ampliado con (a) los 5 .tres válidos (tramos cubren duración, roster sólo con tipos existentes, jefe en núcleo), (b) simulación del spawner con semilla fija (tramo 0 sólo gusanos, miniboss ransomware en el minuto 4, densidad mínima y roster completo en 480 s, jefe en el minuto 7 de núcleo), (c) flujo headless menú→selección→partida→resultados instanciable y navegable por señal, (d) desbloqueo/cripto-bits/mejor resultado persistentes, (e) barra de jefe que refleja daño simulado y rótulo élite. `--import`, `--quit-after 300` y check completo: CHECK OK (exit 0); simulación 540 s de placa_base: ~1270 bajas, nivel 5-6, población máx ~165/320. Nota: el umbral "nivel >= 5" de la simulación sigue siendo sensible al pacing headless (5-6 según ejecución); no se relaja, se vigila.
- **Orientación (decisión del usuario, tras fase 2):** el juego es vertical **portrait** como único modo: viewport base 180x320 (escalado entero conservado), override de ventana 540x960 (múltiplo entero x3) y orientación handheld portrait. El plan original pedía vertical/horizontal, pero el usuario reportó mal comportamiento en apaisado y cambió el requisito (bugfix `odd/tasks/cementerio-bugfix-orientacion.md`, T4). En el mismo arreglo, el panel "Actualización disponible" se compactó y limita su tamaño al viewport dentro de las zonas seguras (con scroll de opciones si hiciera falta), porque desbordaba la pantalla y bloqueaba el nivel (S1/S4). Además se corrigió el conteo de `_pendientes` en `level_up_panel.gd`: cada subida exigía dos accepted (el panel se reabría una vez de más y aplicaba dos mejoras por nivel); ahora un nivel = una elección, y las subidas encadenadas mientras el panel está abierto siguen reabriéndolo.

  Verificación (T4, headless): `check_project.gd` ampliado con (a) rect del panel con 3 opciones dentro del viewport 180x320 y centrado horizontalmente, y (b) 5 subidas encadenadas aceptando la primera opción → nivel final ≥ 6, reanudación tras cada cierre y `panel_nivel` en false. `--import`, `--quit-after 300` y check completo: CHECK OK (exit 0); simulación 900 s: nivel 7, 6 mejoras aceptadas (una por subida), pool máx 320/320, ~140 FPS con ≥250 enemigos.
- **UX del panel de nivel (T5, tras fase 2):** el usuario reportó (S1) que las tarjetas no explicaban qué hacen las armas/pasivos, (S2) ventanas/tarjetas solapadas al terminar un nivel y (S3) que le dieran a elegir entre distintos tipos de opciones. Cambios: (S1/S4) `WeaponData` y `PassiveData` añaden `descripcion_clave` + `descripcion(nivel, nivel_siguiente)` que generan el texto desde sus valores reales (stats por modo de disparo; efectos de pasivo con porcentajes/valores por nivel); salto actual → siguiente en las mejoras; textos es/en en `translations.csv`, nada hardcodeado en la UI. (S2) eliminado el tween de `position:y` dentro del VBoxContainer (el Container fuerza su layout y peleaba con el tween): solo se anima `modulate:a`; las tarjetas viejas se retiran con `remove_child`+`queue_free` (ya no conviven tarjetas viejas y nuevas en un frame) y `_abrir()` garantiza una sola ventana visible (subidas encadenadas). (S3) el sorteo elige una opción por categoría cuando hay ≥3 disponibles (arma nueva, mejora de arma, pasivo nuevo, mejora de pasivo) y rellena con repeticiones solo si no hay más variedad; la evolución mantiene prioridad; la semilla mezcla ahora también el estado del arsenal (mismo contrato: misma semilla + mismos equipos + misma cuarentena → mismas opciones). `SEMILLA_FIJA` de la prueba cambió 12345 → 54321: con el sorteo diverso, la secuencia "aceptar siempre la primera" de 12345 no llegaba a ofrecer ningún pasivo (al inicio hay 2 categorías de arma frente a 1 de pasivo); 54321 da una secuencia variada que ejercita obtención y mejora de pasivos.

  Verificación (T5, headless): `check_project.gd` ampliado con (a) descripción no vacía es/en con números y sin claves sin resolver en los 10 armas + 6 pasivos, (b) 3 opciones de categorías distintas con arsenal mixto en 6 semillas + cuarentena respetada con arsenal casi completo, y (c) tras Reintentar el container queda solo con las tarjetas actuales (sin huérfanas). `--import`, `--quit-after 300` y check completo: CHECK OK (exit 0); simulación 900 s: nivel 5, 4 mejoras aceptadas (una por subida), escaneo 100 %.
- **Confirmación por fase:** cada fase termina con verificación headless y un resumen; el usuario confirma antes de empezar la siguiente.
- **Riesgo y commits:** sin repositorio git propio en el proyecto (la raíz del volumen no es el proyecto); los commits quedan pendientes de decisión del usuario. Cualquier cambio de alto riesgo se revisa antes de entregarse.
- **Documentación viva:** este documento (`FASES.md`) se actualiza al cerrar cada fase moviéndola a "Completada" con su verificación.
