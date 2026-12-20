class_name SlotSound
extends Node
## 効果音をコードで合成して鳴らす（音素材なしで動くように）。

const RATE := 22050
var _players: Array[AudioStreamPlayer] = []
var _cache := {}

func _ready() -> void:
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

## notes: [[周波数Hz, 秒], ...]。周波数0は休符。
func _make(notes: Array, wave := "square") -> AudioStreamWAV:
	var data := PackedByteArray()
	var phase := 0.0
	for n in notes:
		var freq: float = n[0]
		var count := int(RATE * float(n[1]))
		var start := data.size()
		data.resize(start + count * 2)
		for i in count:
			var env := 1.0 - float(i) / count * 0.7
			var v := 0.0
			if freq > 0.0:
				phase = fmod(phase + freq / RATE, 1.0)
				if wave == "square":
					v = 0.25 if phase < 0.5 else -0.25
				else:
					v = sin(phase * TAU) * 0.4
			data.encode_s16(start + i * 2, int(v * env * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s

func play(name: String) -> void:
	if not _cache.has(name):
		match name:
			"bet": _cache[name] = _make([[1200.0, 0.03], [1600.0, 0.03]])
			"lever": _cache[name] = _make([[220.0, 0.05], [440.0, 0.05]], "sine")
			"stop": _cache[name] = _make([[180.0, 0.05]], "sine")
			"pay": _cache[name] = _make([[1318.0, 0.06], [1568.0, 0.06], [2093.0, 0.1]])
			"replay": _cache[name] = _make([[880.0, 0.06], [1175.0, 0.1]])
			"lamp": _cache[name] = _make([[1046.0, 0.08], [0.0, 0.02], [1568.0, 0.08], [0.0, 0.02], [2093.0, 0.25]], "sine")
			"fanfare": _cache[name] = _make([[523.0, 0.12], [659.0, 0.12], [784.0, 0.12], [1046.0, 0.3], [0.0, 0.05], [784.0, 0.1], [1046.0, 0.45]])
			"renchan": _cache[name] = _make([[1568.0, 0.07], [2093.0, 0.07], [1568.0, 0.07], [2093.0, 0.07], [2637.0, 0.4]])
			"end": _cache[name] = _make([[784.0, 0.15], [659.0, 0.15], [523.0, 0.35]], "sine")
			_: return
	for p in _players:
		if not p.playing:
			p.stream = _cache[name]
			p.play()
			return
	_players[0].stream = _cache[name]
	_players[0].play()
