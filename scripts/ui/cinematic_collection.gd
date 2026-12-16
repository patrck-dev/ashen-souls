extends Control

signal closed
signal settings_requested

const TILE := preload("res://scenes/ui/cinematic_collection_tile.tscn")
const Tile := preload("res://scripts/ui/cinematic_collection_tile.gd")
const UNKNOWN := preload("res://assets/runtime/ui/cinematic/states/undiscovered.png")
const NEW := preload("res://assets/runtime/ui/cinematic/states/new-discovery.png")

@export var background_art: Texture2D
@export_range(0.2, 0.42, 0.01) var collection_ratio := 0.30
@export_range(0.2, 0.42, 0.01) var detail_ratio := 0.30

@onready var tools: VBoxContainer = %CollectionTools
@onready var grid: GridContainer = %Grid
@onready var detail: VBoxContainer = %Detail
@onready var settings_button: Button = %Settings


func _ready() -> void:
	($Backdrop/Art as TextureRect).texture = background_art
	%CollectionFrame.size_flags_stretch_ratio = collection_ratio
	%DetailFrame.size_flags_stretch_ratio = detail_ratio
	%Stage.size_flags_stretch_ratio = 1.0 - collection_ratio - detail_ratio
	%Back.pressed.connect(closed.emit)
	settings_button.pressed.connect(settings_requested.emit)
	%Back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


func _tile(parent: Container, action: Callable) -> Tile:
	var tile := TILE.instantiate() as Tile
	parent.add_child(tile)
	tile.pressed.connect(action)
	return tile


func _label(parent: Container, caption: String, variant: StringName = &"Secondary") -> Label:
	var label := Label.new()
	label.text = caption
	label.theme_type_variation = variant
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label
