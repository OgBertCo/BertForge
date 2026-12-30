class_name SoundSynth
extends RefCounted
## Makes a sound from a recipe (BERT-FORGE §13.2): a list of layers, each with
##   w      noise | sine | square | saw | tri              f0, f1   Hz, from and to
##   d      seconds       g  how loud       a  attack, s    decay    how fast it dies (0: evenly until the end)
##   lp, hp cutoffs, Hz (lp1: where lp has got to at the end)       delay  seconds
##   ring   Hz: what is hit rings at that pitch, q: for how long. With noise: wood 6, tin 20, a bell 60
##   grain  so many little cracks a second instead of an even noise: gravel, leaves, snow
##   drive  how hard it's pushed: 2 is a gun, 4 is broken           crush  steps of loudness, fewer is rougher
## take() makes another one of the same: a step, a shot or a punch never sounds exactly like the one before.

const RATE := 32000
const HOW := 1                     # one more whenever sounds are made differently (MusicPieces.HOW)
const WAVES := ["noise", "sine", "square", "saw", "tri"]


## The same recipe again, a little different each time. 0 is the recipe itself.
static func take(layers: Array, i: int) -> Array:
	if i == 0:
		return layers
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(layers)) + i * 7919
	var all := rng.randf_range(0.94, 1.06)
	var out := []
	for l: Dictionary in layers:
		var n := l.duplicate()
		var own := all * rng.randf_range(0.975, 1.025)
		for k: String in ["f0", "f1", "ring"]:
			if n.has(k):
				n[k] = float(n[k]) * own
		for k: String in ["lp", "lp1", "hp"]:
			if n.has(k):
				n[k] = float(n[k]) * rng.randf_range(0.86, 1.16)
		if n.has("decay"):
			n["decay"] = float(n["decay"]) * rng.randf_range(0.88, 1.14)
		if n.has("delay"):
			n["delay"] = float(n["delay"]) * rng.randf_range(0.88, 1.14)
		n["g"] = float(n.get("g", 0.5)) * rng.randf_range(0.88, 1.1)
		n["take"] = i
		out.append(n)
	return out


static func render(layers: Array) -> AudioStreamWAV:
	var total := 0.0
	for l: Dictionary in layers:
		total = maxf(total, float(l.get("d", 0.2)) + float(l.get("delay", 0.0)))
	var n := int(total * RATE) + 1
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(layers))
	for l: Dictionary in layers:
		_layer(buf, l, rng)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(tanh(buf[i] * 1.1) * 30000.0))
	return of(bytes)


## Samples as a sound that can be played.
static func of(bytes: PackedByteArray) -> AudioStreamWAV:
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = bytes
	return st


static func _layer(buf: PackedFloat32Array, l: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := WAVES.find(l.get("w", "noise"))
	var d: float = l.get("d", 0.2)
	var g: float = l.get("g", 0.5)
	var rise := 1.0 / (maxf(l.get("a", 0.002), 0.0001) * RATE)
	var decay: float = l.get("decay", 0.0)
	var f0: float = l.get("f0", 440.0)
	var f1: float = l.get("f1", f0)
	var lp: float = l.get("lp", 0.0)
	var lp1: float = l.get("lp1", lp)
	var hp: float = l.get("hp", 0.0)
	var crush: float = l.get("crush", 0.0)
	var drive: float = l.get("drive", 0.0)
	var ring: float = l.get("ring", 0.0)
	var grain: float = float(l.get("grain", 0.0)) / RATE
	var off := int(float(l.get("delay", 0.0)) * RATE)
	var ln := mini(int(d * RATE), buf.size() - off)
	var phase := 0.0
	var step := 0.0
	var lp_y := 0.0
	var lp_k := 1.0
	var hp_y := 0.0
	var hp_x := 0.0
	var hp_k := exp(-TAU * hp / RATE) if hp > 0.0 else 0.0
	var env := 0.0
	var bit := 0.0
	# what's hit: a filter that goes on swinging at its pitch
	var r := exp(-PI * ring / (maxf(l.get("q", 8.0), 0.5) * RATE)) if ring > 0.0 else 0.0
	var r1 := 2.0 * r * cos(TAU * ring / RATE)
	var r2 := -r * r
	var r_in := (1.0 - r) * 3.0 * sqrt(maxf(ring, 1.0) / 1000.0) + 0.02
	var ya := 0.0
	var yb := 0.0
	var dull := 1.0 / tanh(drive) if drive > 0.0 else 1.0
	for i in ln:
		if i & 15 == 0:
			var t := float(i) / RATE
			var u := t / d
			step = (f0 * pow(f1 / f0, u) if f0 > 0.0 and f1 > 0.0 else f0) / RATE
			if lp > 0.0:
				lp_k = 1.0 - exp(-TAU * lp * pow(lp1 / lp, u) / RATE)
			env = exp(-decay * t) if decay > 0.0 else 1.0 - u
			env *= minf((d - t) / 0.01, 1.0) * g                  # no click at the tail
		var s := 0.0
		if w == 0:
			s = rng.randf() * 2.0 - 1.0
			if grain > 0.0:
				bit *= 0.985
				if rng.randf() < grain:
					bit = rng.randf_range(0.3, 1.6)
				s *= bit
		else:
			phase = fmod(phase + step, 1.0)
			match w:
				1: s = sin(phase * TAU)
				2: s = 1.0 if phase < 0.5 else -1.0
				3: s = phase * 2.0 - 1.0
				4: s = 1.0 - 4.0 * absf(phase - 0.5)
		if crush > 0.0:
			s = round(s * crush) / crush
		if ring > 0.0:
			var y := s * r_in * (1.0 if i < 96 else 0.12) + r1 * ya + r2 * yb        # the blow, and then hardly anything
			yb = ya
			ya = y
			s = y
		if lp > 0.0:
			lp_y += (s - lp_y) * lp_k
			s = lp_y
		if hp > 0.0:
			var y := hp_k * (hp_y + s - hp_x)
			hp_x = s
			hp_y = y
			s = y
		s *= env * minf(i * rise, 1.0)
		if drive > 0.0:
			s = tanh(s * drive) * dull * 0.7
		buf[off + i] += s
