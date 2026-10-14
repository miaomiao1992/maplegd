## Global movement-physics constants, converted from "Map/Physics.img".
##
## Forces are in mass-pixels per second squared (objects have a mass of 100 by default), speeds in pixels
## per second. The defaults are the client's values; they are identical from the 2003 alpha (where they
## were hardcoded) through the pre-Big Bang clients that load them from Physics.img.
class_name PhysicsConstants
extends Resource

## Ground acceleration force while walking.
@export var walk_force: float = 140000.0
## Maximum walking speed.
@export var walk_speed: float = 125.0
## Ground friction force applied when not walking.
@export var walk_drag: float = 80000.0
## Force pulling objects down slopes steeper than they can stand on.
@export var slip_force: float = 60000.0
## Maximum sliding speed on steep slopes.
@export var slip_speed: float = 120.0
## Air/water drag force applied above the maximum swim/fly speed.
@export var float_drag1: float = 100000.0
## Air drag force applied to horizontal momentum while falling.
@export var float_drag2: float = 10000.0
## Scales [member float_drag2] into the speed air control can reach against momentum.
@export var float_coefficient: float = 0.01
@export var swim_force: float = 120000.0
@export var swim_speed: float = 140.0
@export var fly_force: float = 120000.0
@export var fly_speed: float = 200.0
## Gravity acceleration.
@export var gravity_acc: float = 2000.0
## Terminal falling speed.
@export var fall_speed: float = 670.0
## Initial upward speed of a jump.
@export var jump_speed: float = 555.0
## Upper clamp of foothold friction multipliers.
@export var max_friction: float = 2.0
## Lower clamp of foothold friction multipliers.
@export var min_friction: float = 0.05
## Swim speed multiplier while moving vertically.
@export var swim_speed_dec: float = 0.9
## Jump speed reduction while flying.
@export var fly_jump_dec: float = 0.35
