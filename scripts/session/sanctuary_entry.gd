extends Node

const GAME_SCRIPT := preload("res://scripts/session/ashen_game.gd")


func _ready() -> void:
	var tree := get_tree()
	# The editor debugger needs the native SceneTree during game script startup.
	if tree.get_script() == null:
		tree.set_script(GAME_SCRIPT)
	var game := tree as AshenGame
	if game != null:
		game.enter_sanctuary.call_deferred(self)
