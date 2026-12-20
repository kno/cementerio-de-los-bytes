class_name ArsenalRutas
extends RefCounted
## Registry of the game's weapon and passive resource paths
## (Phase 2). Used by the level panel and the headless checks to
## know the full arsenal without loading the resources.

## The 6 base weapons (the ones the roll offers as a "new weapon").
const BASE := [
	"res://resources/weapons/ping_exe.tres",
	"res://resources/weapons/firewall_dll.tres",
	"res://resources/weapons/pulso_emp.tres",
	"res://resources/weapons/scan_beam.tres",
	"res://resources/weapons/antivirus_drone.tres",
	"res://resources/weapons/sudo_strike.tres",
]

## The 6 base weapons + the 4 evolutions.
const TODAS := [
	"res://resources/weapons/ping_exe.tres",
	"res://resources/weapons/firewall_dll.tres",
	"res://resources/weapons/pulso_emp.tres",
	"res://resources/weapons/scan_beam.tres",
	"res://resources/weapons/antivirus_drone.tres",
	"res://resources/weapons/sudo_strike.tres",
	"res://resources/weapons/ping_of_death.tres",
	"res://resources/weapons/great_firewall.tres",
	"res://resources/weapons/blackout.tres",
	"res://resources/weapons/deep_scan.tres",
]

## The 6 passives.
const TODOS := [
	"res://resources/passives/ram_extra.tres",
	"res://resources/passives/cpu_overclock.tres",
	"res://resources/passives/ssd.tres",
	"res://resources/passives/fan.tres",
	"res://resources/passives/cable_usb.tres",
	"res://resources/passives/fuente_poder.tres",
]