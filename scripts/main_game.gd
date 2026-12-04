extends Node
@export var player: Player
# Sets name for fish scene paths
var fishes: Dictionary = {
	"bass": "res://src/gameplay/fishing/fish/bass_swimming.tscn",
	"blue_gill": "res://src/gameplay/fishing/fish/blue_gill_swimming.tscn",
	"trout": "res://src/gameplay/fishing/fish/golden_trout_swimming.tscn"
}

const BACKPACK_UI = preload("res://scripts/backpack_ui.gd")

# Array where fish are added to
var fish_spawned: Array[SwimmingFish] = []

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Check whether we are loading a saved game
	var saved := SaveManager.take_pending()
	if not saved.is_empty():
		SaveManager.restore_player(player, saved)
		
		# Restore the time of day
		$World/DayNightCycle.time_of_day = float(saved["hour"])
		$World/DayNightCycle._apply()
	
	# Sync task availability with the player's restored boat level
	player.task_board.set_boat_level(player.boat_level)
	
	# Show player inventory in hotbar
	$HudLayer/HudRoot/Hotbar.bind_player(player)
	
	# Backpack 
	var backpack_ui = BACKPACK_UI.new()
	$HudLayer/HudRoot.add_child(backpack_ui)
	backpack_ui.bind_player(player)
	
	# Restore the selected hotbar slot
	var hotbar = $HudLayer/HudRoot/Hotbar
	hotbar.select_slot(int(saved.get("selected_slot", 0)))
	
	# Selecting a slot may change the equipped rod
	if not saved.is_empty():
		player.equipped_rod = saved["equipped_rod"]
		
	# Give the pause menu access to game data
	$PauseLayer/PauseMenu.bind_game(player, hotbar, $World/DayNightCycle, saved.is_empty())
	
	# Registers containers
	SceneLoader.register("Level", %World/LevelRoot)
	SceneLoader.register("Entity", %World/EntityRoot)
	SceneLoader.register("Hud", %HudLayer/HudRoot)
	SceneLoader.register("Systems", %Systems)
	
	var fish_manager = SceneLoader.spawn("res://scenes/FishSpawnManager.tscn","Systems") as Manager
	fish_manager.player = $World/LevelRoot/Hoo
	
	var shop = SceneLoader.spawn("res://scenes/ShopKeeper.tscn", "Level")
	shop.player = player
	shop.position = Vector2(200,115)
	
	var buoy_middle = SceneLoader.spawn("res://scenes/buoy/BuoyMiddle.tscn", "Level")
	buoy_middle.set_offset(shop.position)
	buoy_middle.set_bounds()
	fish_manager.buoy = buoy_middle
	shop.buoy = buoy_middle
	
	# Restore unlocked fishing areas
	for level in range(1, player.boat_level + 1):
		buoy_middle.remove_buoy(level)
