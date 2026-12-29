class_name MusicSynth
extends RefCounted
## Loopable background music synthesized at runtime, so music zones work with no audio files.
## Styles: ambient (76 bpm pads), chill (90 bpm keys for hubs), tension (108 bpm pulse),
## combat (140 bpm drums, bass and lead). Each is four bars that loop seamlessly.

const RATE := 22050
const STYLES := {
	"ambient": {"bpm": 76, "chords": [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]},
	"chill": {"bpm": 90, "chords": [[53, 57, 60, 64], [52, 55, 59, 62], [50, 53, 57, 60], [48, 52, 55, 59]]},
	"tension": {"bpm": 108, "chords": [[50, 53, 57], [50, 53, 57], [46, 50, 53], [45, 49, 52]]},
	"combat": {"bpm": 140, "chords": [[52, 55, 59], [48, 52, 55], [50, 54, 57], [47, 51, 54]]},
}


static func bpm(style: String) -> float:
	return float(STYLES.get(style, STYLES.ambient).bpm)


static func midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


static func render(style: String) -> AudioStreamWAV:
	var st: Dictionary = STYLES.get(style, STYLES.ambient)
	var beat := 60.0 / float(st.bpm)
	var bar := beat * 4.0
	var n := int(bar * 4.0 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(style)
	var chords: Array = st.chords
	for b in 4:
		var ch: Array = chords[b]
		var t0 := b * bar
		match style:
			"ambient":
				for note in ch:
					_note(buf, t0, bar * 1.05, midi(note), "tri", 0.10, 0.9, 1.2)
					_note(buf, t0, bar * 1.05, midi(note + 12) * 1.003, "sine", 0.05, 1.2, 1.2)
				for i in 8:
					_note(buf, t0 + i * beat * 0.5, beat * 0.9, midi(float(ch[i % ch.size()]) + 24.0), "sine", 0.035, 0.01, 0.6)
				_note(buf, t0, bar, midi(float(ch[0]) - 12.0), "sine", 0.12, 0.4, 0.8)
			"chill":
				for hit in [0.0, 1.5, 2.0, 3.5]:
					for note in ch:
						_note(buf, t0 + hit * beat, beat * 1.4, midi(note), "keys", 0.07, 0.005, 0.5)
				_note(buf, t0, beat * 1.8, midi(float(ch[0]) - 12.0), "sine", 0.16, 0.01, 0.3)
				_note(buf, t0 + 2.0 * beat, beat * 1.8, midi(float(ch[0]) - 12.0), "sine", 0.14, 0.01, 0.3)
				for i in 8:
					_noise(buf, t0 + (i + 0.5) * beat * 0.5, 0.04, 0.035, rng, 6000.0)
			"tension":
				for note in ch:
					_note(buf, t0, bar, midi(note), "saw", 0.035, 0.6, 0.6, 900.0)
				for i in 8:
					_note(buf, t0 + i * beat * 0.5, beat * 0.42, midi(float(ch[0]) - 24.0), "saw", 0.16, 0.005, 0.08, 500.0)
					_noise(buf, t0 + (i + 0.5) * beat * 0.5, 0.05, 0.05, rng, 7000.0)
				_kick(buf, t0, 0.5)
				_kick(buf, t0 + 2.0 * beat, 0.4)
			"combat":
				for i in 4:
					_kick(buf, t0 + i * beat, 0.7)
					if i % 2 == 1:
						_noise(buf, t0 + i * beat, 0.18, 0.35, rng, 3500.0)
					_noise(buf, t0 + (i + 0.5) * beat, 0.04, 0.08, rng, 8000.0)
				var pat := [0, 12, 0, 0, 12, 0, 7, 0, 0, 12, 0, 0, 12, 0, 10, 7]
				for i in 16:
					_note(buf, t0 + i * beat * 0.25, beat * 0.22, midi(float(ch[0]) - 24.0 + pat[i]), "saw", 0.13, 0.002, 0.05, 700.0)
				for i in 8:
					_note(buf, t0 + i * beat * 0.5, beat * 0.4, midi(float(ch[i % ch.size()]) + 12.0), "square", 0.035, 0.005, 0.1, 2500.0)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, clampi(int(tanh(buf[i] * 1.2) * 26000.0), -32768, 32767))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n
	return s


## Adds a note; tails past the end wrap to the start so the loop is seamless.
static func _note(buf: PackedFloat32Array, start: float, dur: float, freq: float, wave: String, gain: float,
		attack: float, release: float, lp := 0.0) -> void:
	var n := buf.size()
	var s0 := int(start * RATE)
	var samples := int((dur + release) * RATE)
	var phase := 0.0
	var lp_y := 0.0
	var lp_k := 1.0 - exp(-TAU * lp / RATE) if lp > 0.0 else 1.0
	var step := freq / RATE
	for i in samples:
		var t := float(i) / RATE
		phase = fmod(phase + step, 1.0)
		var v := 0.0
		match wave:
			"sine": v = sin(phase * TAU)
			"tri": v = 1.0 - 4.0 * absf(phase - 0.5)
			"saw": v = phase * 2.0 - 1.0
			"square": v = 1.0 if phase < 0.5 else -1.0
			"keys": v = sin(phase * TAU) + 0.3 * sin(phase * TAU * 2.0) * exp(-t * 6.0) + 0.1 * sin(phase * TAU * 3.0)
		if lp > 0.0:
			lp_y += (v - lp_y) * lp_k
			v = lp_y
		var env := minf(t / maxf(attack, 0.001), 1.0)
		if t > dur:
			env *= maxf(1.0 - (t - dur) / release, 0.0)
		if wave == "keys":
			env *= exp(-t * 1.8)
		buf[(s0 + i) % n] += v * env * gain


static func _noise(buf: PackedFloat32Array, start: float, dur: float, gain: float, rng: RandomNumberGenerator, hp := 4000.0) -> void:
	var n := buf.size()
	var s0 := int(start * RATE)
	var samples := int(dur * RATE)
	var k := exp(-TAU * hp / RATE)
	var px := 0.0
	var py := 0.0
	for i in samples:
		var x := rng.randf_range(-1.0, 1.0)
		var y := k * (py + x - px)
		px = x
		py = y
		buf[(s0 + i) % n] += y * gain * exp(-float(i) / RATE * (5.0 / dur))


static func _kick(buf: PackedFloat32Array, start: float, gain: float) -> void:
	var n := buf.size()
	var s0 := int(start * RATE)
	var phase := 0.0
	for i in int(0.3 * RATE):
		var t := float(i) / RATE
		var f := 40.0 + 90.0 * exp(-t * 30.0)
		phase += f / RATE
		buf[(s0 + i) % n] += sin(phase * TAU) * exp(-t * 9.0) * gain
