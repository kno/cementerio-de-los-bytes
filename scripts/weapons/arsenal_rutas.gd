class_name ArsenalRutas
extends RefCounted
## Registro de las rutas de los recursos de weapons y passives del juego
## (Fase 2). Lo usan el panel de level y las comprobaciones headless para
## conocer el arsenal completo sin cargar los recursos.

## Las 6 weapons base (las que ofrece el roll como "weapon nueva").
const BASE := [
	"res://resources/weapons/ping_exe.tres",
	"res://resources/weapons/firewall_dll.tres",
	"res://resources/weapons/pulso_emp.tres",
	"res://resources/weapons/scan_beam.tres",
	"res://resources/weapons/antivirus_dron.tres",
	"res://resources/weapons/sudo_strike.tres",
]

## Las 6 weapons base + las 4 evoluciones.
const TODAS := [
	"res://resources/weapons/ping_exe.tres",
	"res://resources/weapons/firewall_dll.tres",
	"res://resources/weapons/pulso_emp.tres",
	"res://resources/weapons/scan_beam.tres",
	"res://resources/weapons/antivirus_dron.tres",
	"res://resources/weapons/sudo_strike.tres",
	"res://resources/weapons/ping_of_death.tres",
	"res://resources/weapons/great_firewall.tres",
	"res://resources/weapons/blackout.tres",
	"res://resources/weapons/deep_scan.tres",
]

## Los 6 passives.
const TODOS := [
	"res://resources/passives/ram_extra.tres",
	"res://resources/passives/cpu_overclock.tres",
	"res://resources/passives/ssd.tres",
	"res://resources/passives/ventilador.tres",
	"res://resources/passives/cable_usb.tres",
	"res://resources/passives/fuente_poder.tres",
]