// GMRGB demo: a pretend game whose health, abilities and keys are on the keyboard's lights. The keyboard on screen is a virtual
// device, so it works without hardware. Real lights are only touched after "Use my real lights" is pressed.

#macro RD_TEXT  #E8EAF0
#macro RD_DIM   #8D94A6
#macro RD_PANEL #181B22
#macro RD_LINE  #2A2F3A
#macro RD_TEAL  #17C3B2
#macro RD_RED   #FF4D5E

function rd_begin()
{
    global.rd = {
        font: font_add("notosans_bold.ttf", 30, false, false, 32, 255),
        keyboard: rgb_virtual_add("keyboard"),
        strip: rgb_virtual_add("ledstrip", 24),
        health: 0.8, shown: 0.8, menu: false, brightness: 1, real: false, log: [],
        cooldowns: {}, wave: undefined, low: undefined
    };
    var _d = global.rd;

    // The layers, from the bottom up. Each thing in the game has its own, so nothing has to know about the others
    _d.ground = rgb_layer_main();                       // what is there when nothing happens
    _d.abilities = rgb_layer_create(10);                // cooldowns cover the ability keys
    _d.alerts = rgb_layer_create(20);                   // hits and healing
    _d.cover = rgb_layer_create(30, RgbBlend.Normal, 1); // the menu covers everything
    rd_paint();
}

/// What is always there
function rd_paint()
{
    var _d = global.rd;
    rgb_set_all(#0B1430, 1, _d.ground);
    rgb_set_keys("wasd", #17C3B2, 1, _d.ground);
    rgb_set_keys(["q", "e", "r", "f"], #FFB020, 1, _d.ground);
    rgb_set_key(vk_space, #5B6CFF, 1, _d.ground);
    _d.bar = rgb_effect_bar("number_row", _d.health, { layer: _d.ground, color_full: #2BE36B, color_low: #FF2038, color_empty: #160A10 });
    _d.strip_bar = rgb_effect_bar(undefined, _d.health, { layer: _d.ground, types: ["ledstrip", "mousemat"], color_full: #2BE36B, color_low: #FF2038, color_empty: #160A10 });
}

function rd_start(_real, _extra = {})
{
    var _o = { name: "GMRGB demo", description: "Shows what GMRGB does", on_event: rd_on_event };
    if (!_real) _o.backends = []; // only the keyboard on screen
    var _n = struct_get_names(_extra);
    for (var _i = 0; _i < array_length(_n); _i++) _o[$ _n[_i]] = _extra[$ _n[_i]];
    rgb_start(_o);
    rgb_set_brightness(global.rd.brightness);
    global.rd.real = _real;
}

function rd_on_event(_type, _backend, _message)
{
    var _what = ["ready", "lost", "devices", "error"];
    array_insert(global.rd.log, 0, _backend + " " + _what[_type] + ": " + _message);
    if (array_length(global.rd.log) > 5) array_pop(global.rd.log);
}

function rd_hit(_amount)
{
    var _d = global.rd;
    _d.health = clamp(_d.health - _amount, 0, 1);
    if (_amount > 0) rgb_effect_flash(#FF1030, 450, { layer: _d.alerts });
    else rgb_effect_ripple("5", #35FF8A, { layer: _d.alerts, ms: 900, ring: 0.2, reach: 1 });
}

/// The abilities: a key, how long it takes to recover
function rd_ability(_key, _ms)
{
    var _c = global.rd.cooldowns;
    if (struct_exists(_c, _key) && rgb_effect_is_running(_c[$ _key])) return;
    _c[$ _key] = rgb_effect_cooldown(_key, _ms, { layer: global.rd.abilities, color_wait: #FF2038, color_ready: c_white });
    rgb_effect_ripple(_key, #FFB020, { layer: global.rd.alerts, ms: 700, opacity: 0.8 });
}

function rd_menu(_open)
{
    var _d = global.rd;
    _d.menu = _open;
    if (_open) _d.wave = rgb_effect_wave([ #FF2E63, #FFB020, #2BE36B, #17C3B2, #5B6CFF, #B13CFF], { layer: _d.cover, waves_per_second: 0.35, span: 1.1, angle: 20 });
    else rgb_layer_clear(_d.cover);
}

function rd_step()
{
    var _d = global.rd;
    if (keyboard_check_pressed(ord("Q"))) rd_ability("q", 1500);
    if (keyboard_check_pressed(ord("E"))) rd_ability("e", 3000);
    if (keyboard_check_pressed(ord("R"))) rd_ability("r", 5000);
    if (keyboard_check_pressed(ord("F"))) rd_ability("f", 8000);
    if (keyboard_check_pressed(ord("H"))) rd_hit(0.15);
    if (keyboard_check_pressed(ord("J"))) rd_hit(-0.15);
    if (keyboard_check_pressed(vk_tab)) rd_menu(!_d.menu);
    if (keyboard_check_pressed(vk_escape)) game_end();

    _d.shown = lerp(_d.shown, _d.health, 1 - power(0.002, delta_time / 1000000)); // the bar glides
    _d.bar.value = _d.shown;
    _d.strip_bar.value = _d.shown;

    // Nearly dead: the whole keyboard breathes red, under the bar
    var _low = _d.health > 0 && _d.health < 0.3;
    if (_low && is_undefined(_d.low)) _d.low = rgb_effect_pulse(#C00018, { layer: _d.alerts, period: 1100, opacity: 0.55 });
    if (!_low && !is_undefined(_d.low)) { rgb_effect_stop(_d.low); _d.low = undefined; }
}

function rd_text(_x, _y, _text, _size, _color = RD_TEXT, _halign = fa_left)
{
    draw_set_halign(_halign);
    draw_set_valign(fa_middle);
    draw_set_color(_color);
    draw_text_transformed(_x, _y, _text, _size / 40, _size / 40, 0);
}

/// Returns whether it was pressed
function rd_button(_x, _y, _w, _label, _hint = "", _on = false)
{
    var _mx = device_mouse_x_to_gui(0), _my = device_mouse_y_to_gui(0);
    var _hot = _mx >= _x && _mx < _x + _w && _my >= _y && _my < _y + 44;
    draw_set_color(_on ? RD_TEAL : (_hot ? #343B4A : #252A35));
    draw_roundrect_ext(_x, _y, _x + _w, _y + 44, 12, 12, false);
    rd_text(_x + 16, _y + 22, _label, 17, _on ? #06201D : RD_TEXT);
    if (_hint != "") rd_text(_x + _w - 14, _y + 22, _hint, 14, _on ? #06201D : RD_DIM, fa_right);
    return _hot && mouse_check_button_pressed(mb_left);
}

function rd_draw()
{
    var _d = global.rd;
    draw_set_font(_d.font);
    rd_text(60, 46, "GMRGB", 32);
    rd_text(190, 48, "The game's state on the lights of the keyboard", 17, RD_DIM);

    // The keyboard and the strip under it
    draw_set_color(RD_PANEL);
    draw_roundrect_ext(40, 84, 1240, 444, 24, 24, false);
    rgb_draw_keyboard(_d.keyboard, 60, 104, 1160);
    for (var _i = 0; _i < _d.strip.led_count; _i++)
    {
        draw_set_color(rgb_device_color(_d.strip, _i));
        draw_roundrect_ext(60 + _i * 48.4, 428, 60 + _i * 48.4 + 43, 434, 4, 4, false);
    }
    var _key = rgb_draw_keyboard_key_at(60, 104, 1160, device_mouse_x_to_gui(0), device_mouse_y_to_gui(0));
    if (_key != "" && mouse_check_button_pressed(mb_left)) rgb_effect_ripple(_key, c_white, { layer: _d.alerts });

    // The game
    var _y = 468;
    if (rd_button(40, _y, 190, "Take a hit", "H")) rd_hit(0.15);
    if (rd_button(240, _y, 190, "Heal", "J")) rd_hit(-0.15);
    if (rd_button(440, _y, 190, "Menu wave", "Tab", _d.menu)) rd_menu(!_d.menu);
    if (rd_button(40, _y + 54, 140, "Dash", "Q")) rd_ability("q", 1500);
    if (rd_button(190, _y + 54, 140, "Shield", "E")) rd_ability("e", 3000);
    if (rd_button(340, _y + 54, 140, "Blast", "R")) rd_ability("r", 5000);
    if (rd_button(490, _y + 54, 140, "Storm", "F")) rd_ability("f", 8000);
    rd_text(40, _y + 133, "Brightness", 16, RD_DIM);
    draw_set_color(RD_LINE);
    draw_roundrect_ext(150, _y + 130, 630, _y + 138, 6, 6, false);
    draw_set_color(RD_TEAL);
    draw_roundrect_ext(150, _y + 130, 150 + 480 * _d.brightness, _y + 138, 6, 6, false);
    draw_circle(150 + 480 * _d.brightness, _y + 134, 10, false);
    if (mouse_check_button(mb_left) && point_in_rectangle(device_mouse_x_to_gui(0), device_mouse_y_to_gui(0), 140, _y + 114, 640, _y + 154))
    {
        _d.brightness = clamp((device_mouse_x_to_gui(0) - 150) / 480, 0, 1);
        rgb_set_brightness(_d.brightness);
    }
    rd_text(40, _y + 184, "Click a key for a ripple. A cooldown shows on the ability's own key.", 15, RD_DIM);

    // The real lights
    draw_set_color(RD_PANEL);
    draw_roundrect_ext(660, _y, 1240, 696, 24, 24, false);
    if (rd_button(680, _y + 18, 260, _d.real ? "Give my lights back" : "Use my real lights", "", _d.real)) rd_start(!_d.real);
    var _b = ["openrgb", "chroma"], _title = ["OpenRGB", "Razer Chroma"];
    for (var _i = 0; _i < 2; _i++)
    {
        var _state = rgb_backend_state(_b[_i]);
        draw_set_color((_state == "ready") ? #2BE36B : ((_state == "off") ? RD_LINE : #FFB020));
        draw_circle(970 + _i * 120, _y + 33, 6, false);
        rd_text(984 + _i * 120, _y + 32, _title[_i], 15);
        rd_text(984 + _i * 120, _y + 52, _state, 13, RD_DIM);
    }
    var _all = array_filter(rgb_devices(), function(_v) { return _v.backend != "virtual"; });
    var _line = _y + 88;
    for (var _i = 0; _i < min(4, array_length(_all)); _i++)
    {
        rd_text(680, _line, _all[_i].name, 15);
        rd_text(1220, _line, _all[_i].active ? "in use" : (_all[_i].controllable ? "free" : "can't be set"), 14, _all[_i].active ? #2BE36B : RD_DIM, fa_right);
        _line += 22;
    }
    if (array_length(_all) > 4) { rd_text(680, _line, "and " + string(array_length(_all) - 4) + " more", 14, RD_DIM); _line += 22; }
    if (array_length(_all) == 0)
    {
        rd_text(680, _line, _d.real ? "Looking for OpenRGB or Razer's program. Start one of them." : "Not used. Your lights stay as they are until you press the button.", 15, RD_DIM);
        _line += 26;
    }
    for (var _i = 0; _i < array_length(_d.log) && _line < 686; _i++) { rd_text(680, _line, string_copy(_d.log[_i], 1, 70), 13, RD_DIM); _line += 18; }
}
