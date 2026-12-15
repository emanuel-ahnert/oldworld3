class_name DayDial
extends Control
## The day and night on the minimap's corner: a round dial with the sky in it, the sun and the
## moon going round on the day's clock (DayNight.time). They rise on the left, stand highest at
## the top and set on the right behind the dark land in the lower part, so the sun shows by
## day, the moon by night, and how far the day has come is where they stand. The sky's colour
## follows: blue by day, a red-orange glow at dawn and dusk, deep blue at night.

const R := 15.0                   ## px: the dial's radius
const ORBIT := 9.5                ## px: the sun's and moon's way round the centre
const DAY_SKY := Color(0.36, 0.6, 0.9)
const NIGHT_SKY := Color(0.05, 0.08, 0.2)
const LAND := Color(0.16, 0.13, 0.1)
const RIM := Color(0.45, 0.38, 0.25)
const SUN := Color(1.0, 0.86, 0.3)
const MOON := Color(0.85, 0.9, 1.0)

var _t := -1.0


func _init() -> void:
	custom_minimum_size = Vector2(R, R) * 2.0 + Vector2(2, 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_dt: float) -> void:
	var dn := DayNight.instance
	var t := (dn.time if dn.enabled else DayNight.FIXED) if dn else DayNight.FIXED
	if absf(t - _t) > 0.0005:           # (a day is 40 min: redrawn every second or so)
		_t = t
		queue_redraw()


func _draw() -> void:
	var mid := size / 2.0
	var c := mid + Vector2(0, 3)        # the sun's way round a point a little low: more sky than land
	# The sun's height as DayNight.elevation(): sin(TAU * (t - 0.25)) * 60 + 8 degrees, so the
	# horizon stands a little below the centre (the days are a little longer than the nights).
	var a := TAU * (_t - 0.25)
	var horizon := c.y + ORBIT * 8.0 / 60.0
	var elev := sin(a) * 60.0 + 8.0
	var day := smoothstep(-10.0, 12.0, elev)
	var glow := clampf(1.0 - absf(elev - 2.0) / 14.0, 0.0, 1.0)        # dawn and dusk
	var sky := NIGHT_SKY.lerp(DAY_SKY, day).lerp(Color(1.0, 0.5, 0.2), glow * 0.8)
	draw_circle(mid, R + 1.0, Color(0, 0, 0, 0.85))
	draw_circle(mid, R, sky)
	var sun := c + Vector2(-cos(a), -sin(a)) * ORBIT
	var moon := c - (sun - c)
	if day < 1.0:                       # the stars
		var st := Color(1, 1, 1, 0.75 * (1.0 - day))
		for p: Vector2 in [Vector2(-7, -9), Vector2(5, -11), Vector2(9, -4), Vector2(-11, -2), Vector2(1, -5)]:
			draw_rect(Rect2(mid + p, Vector2(1, 1)), st)
	draw_circle(sun, 3.6, Color(1.0, 0.7, 0.2, 0.35))
	draw_circle(sun, 2.8, SUN)
	draw_circle(moon, 2.6, MOON)
	draw_circle(moon + Vector2(1.2, -0.8), 2.1, sky)                  # a crescent
	# The land: the dial's lower part, over what has set.
	var land := PackedVector2Array()
	var h := clampf((horizon - mid.y) / R, -1.0, 1.0)
	var a0 := asin(h)                    # where the horizon meets the rim
	for i in 25:
		var b := lerpf(a0, PI - a0, i / 24.0)
		land.append(mid + Vector2(cos(b), sin(b)) * R)
	draw_colored_polygon(land, LAND)
	draw_line(land[0], land[land.size() - 1], Color(0.55, 0.45, 0.3), 1.0)
	draw_arc(mid, R, 0.0, TAU, 40, RIM, 1.5, true)
