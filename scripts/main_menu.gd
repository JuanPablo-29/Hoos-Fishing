extends Control

@onready var menu := $MenuPanel/VBoxContainer

var confirm: ConfirmationDialog
var error_dialog: AcceptDialog


func _ready() -> void:
	# Connect menu buttons
	menu.get_node("PlayButton").pressed.connect(_on_new_game)
	menu.get_node("LoadButton").pressed.connect(_on_load_game)
	menu.get_node("QuitButton").pressed.connect(_on_quit_pressed)

	# Disable Load Game if there is no saved game
	menu.get_node("LoadButton").disabled = not SaveManager.has_save()

	# Confirmation for starting a new game
	confirm = ConfirmationDialog.new()
	confirm.title = "New Game"
	confirm.dialog_text = "Start a new game?\nYour old save remains\nuntil you save again."

	add_child(confirm)

	# Configure dialog appearance
	confirm.get_label().add_theme_font_size_override("font_size", 10)
	confirm.get_ok_button().add_theme_font_size_override("font_size", 10)
	confirm.get_cancel_button().add_theme_font_size_override("font_size", 10)

	confirm.confirmed.connect(_start_new_game)

	# Dialog for displaying errors
	error_dialog = AcceptDialog.new()
	error_dialog.title = "Error"
	add_child(error_dialog)

	error_dialog.dialog_autowrap = true

	error_dialog.get_label().add_theme_font_size_override("font_size", 10)
	error_dialog.get_ok_button().add_theme_font_size_override("font_size", 10)


# Handle New Game button
func _on_new_game() -> void:
	if SaveManager.has_save():
		confirm.popup_centered(Vector2i(200, 100))
	else:
		_start_new_game()


# Start with default game data
func _start_new_game() -> void:
	SaveManager.pending.clear()

	get_tree().change_scene_to_file(
        "res://scenes/MainGame.tscn"
	)


# Load the previous saved game
func _on_load_game() -> void:
	if SaveManager.prepare_load():

		if get_tree().change_scene_to_file("res://scenes/MainGame.tscn") != OK:
			SaveManager.pending.clear()
			error_dialog.dialog_text = "Could not open game scene."
			error_dialog.popup_centered(Vector2i(200, 100))

	else:
		error_dialog.dialog_text = SaveManager.last_error
		error_dialog.popup_centered(Vector2i(200, 100))


# Exit the application
func _on_quit_pressed() -> void:
	get_tree().quit()
