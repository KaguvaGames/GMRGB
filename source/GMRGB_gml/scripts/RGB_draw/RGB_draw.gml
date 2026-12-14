// GMRGB: draws a keyboard with the colours of a device, for options screens and to work without hardware.

/// @desc Draws a US keyboard that shows the colours a device has now. Uses the current font for the names of the keys.
/// @param {Struct.RgbDevice} _device A keyboard: one of rgb_devices("keyboard"), or one made with rgb_virtual_add
/// @param {Real} _x
/// @param {Real} _y
/// @param {Real} _width The height is 0.2778 of it (6.25 / 22.5)
/// @param {Bool} _names Whether to write the names on the keys
function rgb_draw_keyboard(_device, _x, _y, _width, _names = true)
{
    var _u = _width / 22.5;
    var _list = __rgb_keys().list;
    var _before = [draw_get_color(), draw_get_alpha(), draw_get_halign(), draw_get_valign()];
    draw_set_alpha(1);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    var _r = _u * 0.16;
    for (var _i = 0; _i < array_length(_list); _i++)
    {
        var _k = _list[_i];
        if (!_k.us) continue;
        var _led = _device.__led_of_key[$ string(_i)];
        var _c = is_undefined(_led) ? c_black : _device.__out[_led];
        var _x1 = _x + _k.x * _u + _u * 0.04, _y1 = _y + _k.y * _u + _u * 0.04;
        var _x2 = _x + (_k.x + _k.width) * _u - _u * 0.04, _y2 = _y + (_k.y + _k.height) * _u - _u * 0.04;
        // The cap lets a little through; the light is around it and in its letters, as on a real one
        draw_set_color(merge_color(#1C1F27, _c, 0.75));
        draw_roundrect_ext(_x1, _y1, _x2, _y2, _r, _r, false);
        draw_set_color(merge_color(#12141A, _c, 0.28));
        draw_roundrect_ext(_x1 + _u * 0.07, _y1 + _u * 0.06, _x2 - _u * 0.07, _y2 - _u * 0.1, _r, _r, false);
        if (!_names) continue;
        var _label = __rgb_key_label(_k.name);
        var _size = min(1, (_k.width * _u - _u * 0.3) / max(1, string_width(_label)), _u * 0.5 / max(1, string_height(_label)));
        draw_set_color(merge_color(#5B6070, (color_get_value(_c) > 24) ? merge_color(_c, c_white, 0.35) : #5B6070, 0.9));
        draw_text_transformed((_x1 + _x2) / 2, (_y1 + _y2) / 2 - _u * 0.02, _label, _size, _size, 0);
    }
    draw_set_color(_before[0]);
    draw_set_alpha(_before[1]);
    draw_set_halign(_before[2]);
    draw_set_valign(_before[3]);
}

/// @desc The key of an rgb_draw_keyboard with the same place and size that is at a point, for example under the mouse.
/// @param {Real} _x
/// @param {Real} _y
/// @param {Real} _width
/// @param {Real} _at_x
/// @param {Real} _at_y
/// @returns {String} "" between keys
function rgb_draw_keyboard_key_at(_x, _y, _width, _at_x, _at_y)
{
    var _u = _width / 22.5;
    var _kx = (_at_x - _x) / _u, _ky = (_at_y - _y) / _u;
    var _list = __rgb_keys().list;
    for (var _i = 0; _i < array_length(_list); _i++)
    {
        var _k = _list[_i];
        if (_k.us && _kx >= _k.x && _kx < _k.x + _k.width && _ky >= _k.y && _ky < _k.y + _k.height) return _k.name;
    }
    return "";
}

/// @ignore What is printed on a key
function __rgb_key_label(_name)
{
    static _short = {
        escape: "Esc", print_screen: "Prt", scroll_lock: "Scr", pause: "Pau", backtick: "`", minus: "-", equals: "=", backspace: "Backspace", insert: "Ins",
        home: "Home", page_up: "PgU", num_lock: "Num", numpad_divide: "/", numpad_multiply: "*", numpad_minus: "-", numpad_plus: "+", tab: "Tab",
        left_bracket: "[", right_bracket: "]", backslash: "\\", page_down: "PgD", caps_lock: "Caps", semicolon: ";", quote: "'", enter: "Enter",
        left_shift: "Shift", right_shift: "Shift", comma: ",", period: ".", slash: "/", numpad_enter: "Ent", left_control: "Ctrl", right_control: "Ctrl",
        left_windows: "Win", right_windows: "Win", left_alt: "Alt", right_alt: "Alt", space: "", menu: "Menu", numpad_period: ".",
    };
    static _arrows = { up: "Up", down: "Dn", left: "Lf", right: "Rt", end_: "End", delete_: "Del" };
    if (struct_exists(_short, _name)) return _short[$ _name];
    if (_name == "delete" || _name == "end") return _arrows[$ _name + "_"];
    if (struct_exists(_arrows, _name)) return _arrows[$ _name];
    if (string_pos("numpad_", _name) == 1) return string_delete(_name, 1, 7);
    return string_upper(_name);
}
