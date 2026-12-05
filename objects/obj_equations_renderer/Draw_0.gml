/// @description Draws all instances with equations
// would be nicer to determine this set dynamically

var _all_enemies = get_all_enemy_instances()
var _bonus_items = get_array_of_instances(obj_bonus_item_parent)

var _all_drawable = array_concat(_all_enemies, _bonus_items)
var _drawable_count = array_length(_all_drawable)

// memoize each enemy's distance to player center
var _enemy_distances = {}
for (var _i = 0; _i < _drawable_count; _i++) {
	var _this_enemy = _all_drawable[_i]
	_enemy_distances[_this_enemy] = point_distance(_this_enemy.x, _this_enemy.y, global.xcenter, global.ycenter)
}

// sort by distance, closest first: the closest equation is the one on top
array_sort(_all_drawable, method({_distances: _enemy_distances}, function(_e1, _e2) {
	// sign() keeps the comparator consistent -- array_sort treats the result as an integer, so float differences under 1 would read as "equal"
	return sign(_distances[_e1] - _distances[_e2])
}))

// Overlapping equations: the boxes are see-through, so an equation underneath would show its text through the one on
// top and make it hard to read. The depth buffer hides the covered part instead: drawing front to back, each box
// (and its text) writes its depth, and each later -- farther -- equation fails the depth test wherever a closer one
// already drew, so it isn't drawn there at all. The game behind still shows through the top box.
// Pushed/popped so depth testing never leaks into anything else drawn this frame
gpu_push_state()
// start from a clean depth buffer: nothing else in the game uses it, but it may hold whatever was drawn before us
draw_clear_depth(1)
gpu_set_ztestenable(true)
gpu_set_zwriteenable(true)
gpu_set_zfunc(cmpfunc_lessequal) // lessequal so an equation's text passes over its own box, drawn at the same depth

for (var _i = 0; _i < _drawable_count; _i++) {
	// each equation a step farther than the one before it (larger depth = farther away)
	gpu_set_depth(depth + _i)
	instance_draw_equation(_all_drawable[_i])
}

gpu_pop_state()