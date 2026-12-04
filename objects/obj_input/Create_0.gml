message = "";

// device_index: -1 = keyboard, 0+ = gamepad device number, <= -2 = Remote Play guest keyboard
// (see scr_remote_play_input; set by obj_game_controller at creation)
if (is_undefined(device_index)) {
	device_index = global.player_device_map[$ owner_player_id] ?? -1
}

// All inputs are local in RPT couch co-op
is_controlled = true
my_color = get_player_color(owner_player_id)

// --------------------------------------------------------
// DETERMINE POSITION FOR THIS INPUT
// this may not be immediately inuitive, but this logic ensures the correct input locations for each player
var _top_y = 40
var _bottom_y = global.room_height - 40

// TODO: DeviceSizeCheck
var _multiplayer_input_shift_off_center = global.room_width * 0.15

var _left_x = global.xcenter - _multiplayer_input_shift_off_center
var _right_x = global.xcenter + _multiplayer_input_shift_off_center

// if it's solo or there are 3 and we're the third, we align center
var _align_center = global.is_solo || get_players_count() == 3 && get_player_number(owner_player_id) == 2
var _align_bottom = global.is_coop && get_player_number(owner_player_id) > 1


y = _align_bottom ? _bottom_y : _top_y
initial_x = _align_center ? global.xcenter : ((get_player_number(owner_player_id) % 2) == 0 ? _left_x : _right_x)

// --------------------------------------------------------

x = initial_x
render_x = x

min_box_width = 80
streak_ratio = 0
draw_streak_ratio = 0
shake_start = undefined

// how long we shake for (milliseconds)
total_shake_time = 500
// how many shakes we do
total_shakes = 3
shake_magnitude = 10
last_guess = ""
guess_numeric = 0

my_bounds = undefined
streak_fire = undefined

function size_streak_fire() {
	part_emitter_region(streak_fire.system, streak_fire.emitter, 0, my_bounds.width, 0, 0, ps_shape_rectangle, ps_distr_linear);
	part_system_position(streak_fire.system, my_bounds.x0, my_bounds.y1)		
}

// turns the box red and shakes it (see Step/Draw); Alarm 0 stops it
function start_shake() {
	shake_start = get_play_time()
	// total_shake_time is in milliseconds
	alarm[0] = game_get_speed(gamespeed_fps) * total_shake_time / 1000
}
