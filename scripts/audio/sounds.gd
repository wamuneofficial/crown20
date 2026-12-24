class_name Sounds
extends Node

enum Id { HIT, SHOT, SHIELD, DEATH, POTION, SMOKE, CROWN, FINISH }

const MIX_RATE: int = 22050
# Доля от предела громкости. Запас нужен, когда звуков сразу много.
const LOUDNESS: float = 0.5
# Звук нарастает не мгновенно, иначе в начале слышен щелчок.
const FADE_IN_TIME: float = 0.005
# Дальше этого расстояния от центра экрана звук не слышен.
const HEARING_DISTANCE: float = 1200.0

# Звук состоит из частей. Числа по порядку: начало и длина в секундах,
# частота в начале и в конце, доля шума от 0 до 1.
const PARTS: Dictionary[Id, Array] = {
	Id.HIT: [[0.0, 0.14, 190.0, 60.0, 0.45]],
	Id.SHOT: [[0.0, 0.16, 520.0, 170.0, 0.25]],
	Id.SHIELD: [[0.0, 0.3, 940.0, 900.0, 0.1], [0.0, 0.2, 1510.0, 1450.0, 0.1]],
	Id.DEATH: [[0.0, 0.55, 320.0, 70.0, 0.15]],
	Id.POTION: [
		[0.0, 0.12, 300.0, 460.0, 0.0],
		[0.12, 0.12, 360.0, 560.0, 0.0],
		[0.24, 0.16, 430.0, 720.0, 0.0],
	],
	Id.SMOKE: [[0.0, 0.7, 120.0, 40.0, 0.85]],
	Id.CROWN: [[0.0, 0.18, 660.0, 660.0, 0.0], [0.14, 0.4, 990.0, 990.0, 0.0]],
	Id.FINISH: [
		[0.0, 0.25, 392.0, 392.0, 0.0],
		[0.2, 0.25, 523.0, 523.0, 0.0],
		[0.4, 0.25, 659.0, 659.0, 0.0],
		[0.6, 0.8, 784.0, 784.0, 0.0],
	],
}

var streams: Dictionary[Id, AudioStreamWAV] = {}


# Звуки создаются один раз при запуске игры.
func _ready() -> void:
	for id in PARTS:
		streams[id] = _create_stream(PARTS[id])


# Звук в точке карты: чем дальше от центра экрана, тем тише.
func play(id: Id, point: Vector2) -> void:
	var player := AudioStreamPlayer2D.new()
	player.stream = streams[id]
	player.position = point
	player.max_distance = HEARING_DISTANCE
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


# Звук без места: одинаково слышен всем.
func play_everywhere(id: Id) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = streams[id]
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


func _create_stream(parts: Array) -> AudioStreamWAV:
	var samples: PackedFloat32Array = []
	for part: Array in parts:
		_add_part(samples, part[0], part[1], part[2], part[3], part[4])
	# Самое громкое место у всех звуков одинаковое.
	var peak: float = 0.0
	for sample in samples:
		peak = maxf(peak, absf(sample))

	var data: PackedByteArray = []
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(samples[i] / peak * LOUDNESS * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = data
	return stream


func _add_part(
	samples: PackedFloat32Array,
	start: float,
	length: float,
	first_frequency: float,
	last_frequency: float,
	noise_share: float,
) -> void:
	var first: int = int(start * MIX_RATE)
	var count: int = int(length * MIX_RATE)
	if samples.size() < first + count:
		samples.resize(first + count)
	var phase: float = 0.0
	for i in count:
		var progress: float = float(i) / count
		phase += TAU * lerpf(first_frequency, last_frequency, progress) / MIX_RATE
		var wave: float = lerpf(sin(phase), randf_range(-1.0, 1.0), noise_share)
		var fade_in: float = minf(i / (FADE_IN_TIME * MIX_RATE), 1.0)
		var fade_out: float = (1.0 - progress) * (1.0 - progress)
		samples[first + i] += wave * fade_in * fade_out
