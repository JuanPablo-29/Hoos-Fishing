extends Node
# Autoload (Project Settings > Globals > Autoload, name "AudioManager").
# Plays the cat meow sound effect.

const SFX_MEOW: AudioStream = preload("res://assets/Audio/cat_meow.ogg")

@export var sfx_volume_db: float = -10.0


func play_meow() -> void:
	var sfx := AudioStreamPlayer.new()
	sfx.stream = SFX_MEOW
	sfx.volume_db = sfx_volume_db
	add_child(sfx)
	sfx.finished.connect(sfx.queue_free)
	sfx.play()
