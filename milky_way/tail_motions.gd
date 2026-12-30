extends RefCounted
## Milky Way's copy of Lively Manes and Tails 1.0.0 motions.gd (modChad), unchanged.
##
## Lively Manes and Tails' motions, ported from the approved Blender bend test
## (renders/lively_manes_and_tails/blender/tail_bend_test.py, reviewed on all of the Mane Six 2026-11-28).
##
## A motion gives, for each of the six tail joints, a target turn in degrees: Vector2(yaw, pitch)
## in the pony's own frame (yaw about her up axis, + puts the tip toward her right; pitch about her
## side axis, + lifts). Each joint's turn is relative to the joint above it, as the game's chain is.
## The first DOCK joints are the dock (bone and muscle) and follow the target exactly; the rest are
## hair, soft springs toward the target that the dock throws around (tail_layer.gd).
##
## `local` is seconds since the motion started, `dur` its length (held motions have it pushed
## back while their trigger lasts, so their fade-out waits), `i` the joint 0..5.

const DOCK := 2
const JOINTS := 6

## name -> [seconds, held (extended while its trigger lasts), what it's for]
const MOTIONS := {
	"wag": [2.4, false, "happy: side-to-side wave"],
	"lash": [2.0, false, "annoyed or angry: flicks up, hair whips the other way"],
	"hook": [3.0, false, "tail held high, the hair drooping over"],
	"sway": [4.0, true, "relaxed: a slow lazy swing"],
	"tuck": [3.0, true, "shy, sad or scared: pulled down and in"],
	"surprise": [2.2, false, "a quick jolt up, then sinks back"],
	"excited": [2.6, true, "excited: raised with a fast wag"],
	"tip_flick": [2.8, true, "suspicious or confused: the tip twitches aside"],
	"trot": [2.6, true, "moving: bobs with each stride"],
	"swish_slow": [2.0, false, "amused: one slow swish"],
	"swish_quick": [1.4, false, "crooked smile: one quick swish"],
	"twitch": [1.2, false, "asleep: a small twitch of the dock now and then"],
	"gallop": [4.0, true, "galloping: the tail streams back nearly level"],
}


static func smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func envelope(t: float, start: float, end: float, fade_in: float, fade_out: float) -> float:
	return smooth((t - start) / fade_in) * smooth((end - t) / fade_out)


static func target(name: String, local: float, dur: float, i: int, side: float = 1.0) -> Vector2:
	match name:
		"wag": return wag(local, dur, i)
		"lash": return lash(local, i)
		"hook": return hook(local, dur, i)
		"sway": return sway(local, dur, i)
		"tuck": return tuck(local, dur, i)
		"surprise": return surprise(local, i)
		"excited": return excited(local, dur, i)
		"tip_flick": return tip_flick(local, dur, i)
		"trot": return trot(local, dur, i)
		"swish_slow": return swish(local, i, 1.1, [18.0, 14.0], side)
		"swish_quick": return swish(local, i, 0.35, [24.0, 18.0], side)
		"twitch": return twitch(local, i, side)
		"gallop": return gallop(local, dur, i)
	return Vector2.ZERO


static func wag(local: float, dur: float, i: int) -> Vector2:
	if i >= DOCK: return Vector2.ZERO
	var amp: float = [16.0, 12.0][i]
	var e := envelope(local, 0.0, dur, 0.3, 0.3)
	return Vector2(amp * e * sin(TAU * 2.2 * local - 0.5 * i), 0.0)


## One upward whip of the dock (aj_tail.gif): lifts to 1 by .28 s, a beat at the top, thrown down
## past rest by .42 s (the hair carries on upward, straightens and bends the other way), then eases
## back to rest by .9 s.
static func throw(x: float) -> float:
	if x <= 0.0: return 0.0
	if x < 0.28: return smooth(x / 0.28)
	if x < 0.32: return 1.0
	if x < 0.42: return 1.0 - 1.2 * smooth((x - 0.32) / 0.10)
	if x < 0.9: return -0.2 * (1.0 - smooth((x - 0.42) / 0.48))
	return 0.0


static func lash(local: float, i: int) -> Vector2:
	if i >= DOCK: return Vector2.ZERO
	var g := throw(local - 0.15 - 0.03 * i)
	return Vector2([10.0, 6.0][i] * g, [50.0, 30.0][i] * g)


static func hook(local: float, dur: float, i: int) -> Vector2:
	var pose: float = [55.0, 25.0, 10.0, -25.0, -35.0, -35.0][i]
	var e := envelope(local, 0.0, dur, 0.5, 0.6)
	var sway_amp: float = [6.0, 5.0, 0.0, 0.0, 0.0, 0.0][i]
	return Vector2(sway_amp * sin(TAU * 0.8 * local) * e, pose * e)


static func sway(local: float, dur: float, i: int) -> Vector2:
	if i >= DOCK: return Vector2.ZERO
	var e := envelope(local, 0.0, dur, 0.6, 0.6)
	var yaw: float = [7.0, 5.0][i] * sin(TAU * 0.45 * local)
	var pitch: float = [4.0, 2.0][i] * sin(TAU * 0.225 * local)
	return Vector2(yaw * e, pitch * e)


static func tuck(local: float, dur: float, i: int) -> Vector2:
	var e := envelope(local, 0.0, dur, 0.6, 0.7)
	var pose: float = [-30.0, -15.0, -8.0, -6.0, -4.0, 0.0][i]
	var tremble_amp: float = [1.5, 1.0, 0.0, 0.0, 0.0, 0.0][i]
	var tremble := tremble_amp * sin(TAU * 6.0 * local) * envelope(local, 0.6, dur - 0.7, 0.3, 0.3)
	return Vector2(tremble, pose * e + tremble)


static func surprise(local: float, i: int) -> Vector2:
	if i >= DOCK: return Vector2.ZERO
	var x := local - 0.2 - 0.02 * i
	var g := 0.0
	if x <= 0.0: g = 0.0
	elif x < 0.15: g = smooth(x / 0.15)
	elif x < 0.55: g = 1.0
	else: g = 1.0 - smooth((x - 0.55) / 0.8)
	return Vector2(0.0, [45.0, 25.0][i] * g)


static func excited(local: float, dur: float, i: int) -> Vector2:
	var e := envelope(local, 0.0, dur, 0.4, 0.5)
	var lift: float = [40.0, 20.0, 5.0, -5.0, -10.0, -10.0][i]
	var yaw_amp: float = [14.0, 10.0, 0.0, 0.0, 0.0, 0.0][i]
	var yaw := yaw_amp * sin(TAU * 3.0 * local) * envelope(local, 0.3, dur - 0.3, 0.2, 0.3)
	return Vector2(yaw * e, lift * e)


static func tip_flick(local: float, dur: float, i: int) -> Vector2:
	if i < 4: return Vector2.ZERO
	var x := fmod(local - 0.3, 1.1) if local > 0.3 else 1.0
	var g := sin(PI * x / 0.18) if x < 0.18 else 0.0
	var side := 1.0 if int(maxf(local - 0.3, 0.0) / 1.1) % 2 == 0 else -1.0
	return Vector2(side * [25.0, 35.0][i - 4] * g * envelope(local, 0.0, dur, 0.1, 0.4), 0.0)


static func trot(local: float, dur: float, i: int) -> Vector2:
	if i >= DOCK: return Vector2.ZERO
	var e := envelope(local, 0.0, dur, 0.4, 0.5)
	var pitch: float = [6.0, 4.0][i] * sin(TAU * 2.6 * local) + [8.0, 4.0][i]
	var yaw: float = [3.0, 2.0][i] * sin(TAU * 1.3 * local)
	return Vector2(yaw * e, pitch * e)


## One swish to `side` and back: a half sine over `swing` seconds on the dock; the hair trails it.
## Amused: slow (1.1 s); crooked smile: quick (.35 s).
static func swish(local: float, i: int, swing: float, amps: Array, side: float) -> Vector2:
	if i >= DOCK: return Vector2.ZERO
	var x := local - 0.1 - 0.03 * i
	if x <= 0.0 or x >= swing: return Vector2.ZERO
	return Vector2(side * float(amps[i]) * sin(PI * x / swing), 0.0)


## Asleep (user, 2026-11-29): a small quick twitch of the dock, .25 s, either a flick up or a flick
## to one side (picked by `side`: + up, - aside, at random per twitch); the hair, draped or laid
## out, follows through the springs.
static func twitch(local: float, i: int, side: float) -> Vector2:
	if i >= DOCK: return Vector2.ZERO
	var x := local - 0.05 - 0.02 * i
	if x <= 0.0 or x >= 0.25: return Vector2.ZERO
	var g := sin(PI * x / 0.25) * (1.0 if i == 0 else 0.7)
	return Vector2(7.0 * g, 0.0) if side < 0.0 else Vector2(0.0, 8.0 * g)


## Galloping (run references, approved in the bend test 2026-11-29): the game's springs don't
## answer steady speed, so without this a galloping tail hangs as if she stood still. The dock
## lifts (45/15°) with a small bob in time with the stride (2.6 Hz); the hair is pulled a little
## straighter (targets 8/7/6/5° up) with a low ripple (4°) running down it.
static func gallop(local: float, dur: float, i: int) -> Vector2:
	var e := envelope(local, 0.0, dur, 0.5, 0.6)
	if i < DOCK:
		var lift: float = [45.0, 15.0][i] + [3.0, 2.0][i] * sin(TAU * 2.6 * local)
		var yaw: float = [2.0, 1.0][i] * sin(TAU * 1.3 * local)
		return Vector2(yaw * e, lift * e)
	var straight: float = [8.0, 7.0, 6.0, 5.0][i - DOCK]
	var ripple := 4.0 * sin(TAU * 3.0 * local - 0.9 * (i - DOCK))
	return Vector2(ripple * e, straight * e)
