class_name WeaponStats
extends Resource
## Estadísticas de un arma en un nivel concreto. Cada arma base tiene 5
## niveles (sub-resources dentro de su .tres); las evoluciones tienen 1.
## Los multiplicadores agregados de los pasivos NO se aplican aquí: los aplica
## el Arsenal al disparar (ver scripts/weapons/arsenal.gd).

## Daño base por impacto.
@export_range(0.1, 500.0) var dano := 10.0
## Disparos por segundo.
@export_range(0.05, 20.0) var cadencia := 2.0
## Proyectiles por disparo (ignorado en anillo/onda/rayo).
@export_range(1, 8) var proyectiles := 1
## Enemigos adicionales que atraviesa el proyectil o el rayo.
@export_range(0, 8) var penetracion := 0
## Velocidad del proyectil en px/s.
@export_range(10.0, 1000.0) var velocidad := 190.0
## Radio de anillo/onda/órbita del dron en px (0 si no aplica).
@export_range(0.0, 400.0) var radio := 0.0
@export_range(0.0, 1.0) var prob_critico := 0.15
@export_range(1.0, 5.0) var mult_critico := 2.0
## Radio de detectado/apuntado al enemigo más cercano en px.
@export_range(20.0, 800.0) var rango := 160.0
## Segundos de aturdimiento que aplica la onda (0 si no aplica).
@export_range(0.0, 5.0) var aturdir := 0.0
## Color de estela/brillo/onda del arma en este nivel.
@export var color := Color("00E5FF")