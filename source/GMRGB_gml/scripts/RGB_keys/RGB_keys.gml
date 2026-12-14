// GMRGB: every key it knows, with its name here, in OpenRGB, in Razer Chroma (row * 256 + column), in Logitech's SDK,
// GameMaker's vk code, and where it sits on a US keyboard, in key widths.
//
// Names are lower case with "_": "w", "1", "f5", "escape", "left_shift", "numpad_7", "up". Anywhere a key is asked for you
// can also pass a vk code (vk_space, ord("W")), the character ("[", "-"), a group (see rgb_key_groups), or an array of these.

/// @ignore [name, OpenRGB name, Razer, Logitech, vk, x, y, width, height]. -1: it has none. y < 0: not on a US keyboard
function __rgb_key_rows()
{
    return [
        ["escape", "escape", 0x0001, 0x01, 27, 0, 0, 1, 1],
        ["f1", "f1", 0x0003, 0x3B, 112, 2, 0, 1, 1], ["f2", "f2", 0x0004, 0x3C, 113, 3, 0, 1, 1],
        ["f3", "f3", 0x0005, 0x3D, 114, 4, 0, 1, 1], ["f4", "f4", 0x0006, 0x3E, 115, 5, 0, 1, 1],
        ["f5", "f5", 0x0007, 0x3F, 116, 6.5, 0, 1, 1], ["f6", "f6", 0x0008, 0x40, 117, 7.5, 0, 1, 1],
        ["f7", "f7", 0x0009, 0x41, 118, 8.5, 0, 1, 1], ["f8", "f8", 0x000A, 0x42, 119, 9.5, 0, 1, 1],
        ["f9", "f9", 0x000B, 0x43, 120, 11, 0, 1, 1], ["f10", "f10", 0x000C, 0x44, 121, 12, 0, 1, 1],
        ["f11", "f11", 0x000D, 0x57, 122, 13, 0, 1, 1], ["f12", "f12", 0x000E, 0x58, 123, 14, 0, 1, 1],
        ["print_screen", "print screen", 0x000F, 0x137, 44, 15.25, 0, 1, 1],
        ["scroll_lock", "scroll lock", 0x0010, 0x46, 145, 16.25, 0, 1, 1],
        ["pause", "pause/break", 0x0011, 0x45, 19, 17.25, 0, 1, 1],

        ["backtick", "`", 0x0101, 0x29, 192, 0, 1.25, 1, 1],
        ["1", "1", 0x0102, 0x02, 49, 1, 1.25, 1, 1], ["2", "2", 0x0103, 0x03, 50, 2, 1.25, 1, 1],
        ["3", "3", 0x0104, 0x04, 51, 3, 1.25, 1, 1], ["4", "4", 0x0105, 0x05, 52, 4, 1.25, 1, 1],
        ["5", "5", 0x0106, 0x06, 53, 5, 1.25, 1, 1], ["6", "6", 0x0107, 0x07, 54, 6, 1.25, 1, 1],
        ["7", "7", 0x0108, 0x08, 55, 7, 1.25, 1, 1], ["8", "8", 0x0109, 0x09, 56, 8, 1.25, 1, 1],
        ["9", "9", 0x010A, 0x0A, 57, 9, 1.25, 1, 1], ["0", "0", 0x010B, 0x0B, 48, 10, 1.25, 1, 1],
        ["minus", "-", 0x010C, 0x0C, 189, 11, 1.25, 1, 1], ["equals", "=", 0x010D, 0x0D, 187, 12, 1.25, 1, 1],
        ["backspace", "backspace", 0x010E, 0x0E, 8, 13, 1.25, 2, 1],
        ["insert", "insert", 0x010F, 0x152, 45, 15.25, 1.25, 1, 1], ["home", "home", 0x0110, 0x147, 36, 16.25, 1.25, 1, 1],
        ["page_up", "page up", 0x0111, 0x149, 33, 17.25, 1.25, 1, 1],
        ["num_lock", "num lock", 0x0112, 0x145, 144, 18.5, 1.25, 1, 1],
        ["numpad_divide", "number pad /", 0x0113, 0x135, 111, 19.5, 1.25, 1, 1],
        ["numpad_multiply", "number pad *", 0x0114, 0x37, 106, 20.5, 1.25, 1, 1],
        ["numpad_minus", "number pad -", 0x0115, 0x4A, 109, 21.5, 1.25, 1, 1],

        ["tab", "tab", 0x0201, 0x0F, 9, 0, 2.25, 1.5, 1],
        ["q", "q", 0x0202, 0x10, 81, 1.5, 2.25, 1, 1], ["w", "w", 0x0203, 0x11, 87, 2.5, 2.25, 1, 1],
        ["e", "e", 0x0204, 0x12, 69, 3.5, 2.25, 1, 1], ["r", "r", 0x0205, 0x13, 82, 4.5, 2.25, 1, 1],
        ["t", "t", 0x0206, 0x14, 84, 5.5, 2.25, 1, 1], ["y", "y", 0x0207, 0x15, 89, 6.5, 2.25, 1, 1],
        ["u", "u", 0x0208, 0x16, 85, 7.5, 2.25, 1, 1], ["i", "i", 0x0209, 0x17, 73, 8.5, 2.25, 1, 1],
        ["o", "o", 0x020A, 0x18, 79, 9.5, 2.25, 1, 1], ["p", "p", 0x020B, 0x19, 80, 10.5, 2.25, 1, 1],
        ["left_bracket", "[", 0x020C, 0x1A, 219, 11.5, 2.25, 1, 1], ["right_bracket", "]", 0x020D, 0x1B, 221, 12.5, 2.25, 1, 1],
        ["backslash", "\\", 0x020E, 0x2B, 220, 13.5, 2.25, 1.5, 1],
        ["delete", "delete", 0x020F, 0x153, 46, 15.25, 2.25, 1, 1], ["end", "end", 0x0210, 0x14F, 35, 16.25, 2.25, 1, 1],
        ["page_down", "page down", 0x0211, 0x151, 34, 17.25, 2.25, 1, 1],
        ["numpad_7", "number pad 7", 0x0212, 0x47, 103, 18.5, 2.25, 1, 1], ["numpad_8", "number pad 8", 0x0213, 0x48, 104, 19.5, 2.25, 1, 1],
        ["numpad_9", "number pad 9", 0x0214, 0x49, 105, 20.5, 2.25, 1, 1], ["numpad_plus", "number pad +", 0x0215, 0x4E, 107, 21.5, 2.25, 1, 2],

        ["caps_lock", "caps lock", 0x0301, 0x3A, 20, 0, 3.25, 1.75, 1],
        ["a", "a", 0x0302, 0x1E, 65, 1.75, 3.25, 1, 1], ["s", "s", 0x0303, 0x1F, 83, 2.75, 3.25, 1, 1],
        ["d", "d", 0x0304, 0x20, 68, 3.75, 3.25, 1, 1], ["f", "f", 0x0305, 0x21, 70, 4.75, 3.25, 1, 1],
        ["g", "g", 0x0306, 0x22, 71, 5.75, 3.25, 1, 1], ["h", "h", 0x0307, 0x23, 72, 6.75, 3.25, 1, 1],
        ["j", "j", 0x0308, 0x24, 74, 7.75, 3.25, 1, 1], ["k", "k", 0x0309, 0x25, 75, 8.75, 3.25, 1, 1],
        ["l", "l", 0x030A, 0x26, 76, 9.75, 3.25, 1, 1],
        ["semicolon", ";", 0x030B, 0x27, 186, 10.75, 3.25, 1, 1], ["quote", "'", 0x030C, 0x28, 222, 11.75, 3.25, 1, 1],
        ["enter", "enter", 0x030E, 0x1C, 13, 12.75, 3.25, 2.25, 1],
        ["numpad_4", "number pad 4", 0x0312, 0x4B, 100, 18.5, 3.25, 1, 1], ["numpad_5", "number pad 5", 0x0313, 0x4C, 101, 19.5, 3.25, 1, 1],
        ["numpad_6", "number pad 6", 0x0314, 0x4D, 102, 20.5, 3.25, 1, 1],

        ["left_shift", "left shift", 0x0401, 0x2A, 160, 0, 4.25, 2.25, 1],
        ["z", "z", 0x0403, 0x2C, 90, 2.25, 4.25, 1, 1], ["x", "x", 0x0404, 0x2D, 88, 3.25, 4.25, 1, 1],
        ["c", "c", 0x0405, 0x2E, 67, 4.25, 4.25, 1, 1], ["v", "v", 0x0406, 0x2F, 86, 5.25, 4.25, 1, 1],
        ["b", "b", 0x0407, 0x30, 66, 6.25, 4.25, 1, 1], ["n", "n", 0x0408, 0x31, 78, 7.25, 4.25, 1, 1],
        ["m", "m", 0x0409, 0x32, 77, 8.25, 4.25, 1, 1], ["comma", ",", 0x040A, 0x33, 188, 9.25, 4.25, 1, 1],
        ["period", ".", 0x040B, 0x34, 190, 10.25, 4.25, 1, 1], ["slash", "/", 0x040C, 0x35, 191, 11.25, 4.25, 1, 1],
        ["right_shift", "right shift", 0x040E, 0x36, 161, 12.25, 4.25, 2.75, 1],
        ["up", "up arrow", 0x0410, 0x148, 38, 16.25, 4.25, 1, 1],
        ["numpad_1", "number pad 1", 0x0412, 0x4F, 97, 18.5, 4.25, 1, 1], ["numpad_2", "number pad 2", 0x0413, 0x50, 98, 19.5, 4.25, 1, 1],
        ["numpad_3", "number pad 3", 0x0414, 0x51, 99, 20.5, 4.25, 1, 1], ["numpad_enter", "number pad enter", 0x0415, 0x11C, -1, 21.5, 4.25, 1, 2],

        ["left_control", "left control", 0x0501, 0x1D, 162, 0, 5.25, 1.25, 1], ["left_windows", "left windows", 0x0502, 0x15B, 91, 1.25, 5.25, 1.25, 1],
        ["left_alt", "left alt", 0x0503, 0x38, 164, 2.5, 5.25, 1.25, 1], ["space", "space", 0x0507, 0x39, 32, 3.75, 5.25, 6.25, 1],
        ["right_alt", "right alt", 0x050B, 0x138, 165, 10, 5.25, 1.25, 1], ["right_windows", "right windows", -1, 0x15C, 92, 11.25, 5.25, 1.25, 1],
        ["menu", "menu", 0x050D, 0x15D, 93, 12.5, 5.25, 1.25, 1], ["right_control", "right control", 0x050E, 0x11D, 163, 13.75, 5.25, 1.25, 1],
        ["left", "left arrow", 0x050F, 0x14B, 37, 15.25, 5.25, 1, 1], ["down", "down arrow", 0x0510, 0x150, 40, 16.25, 5.25, 1, 1],
        ["right", "right arrow", 0x0511, 0x14D, 39, 17.25, 5.25, 1, 1],
        ["numpad_0", "number pad 0", 0x0513, 0x52, 96, 18.5, 5.25, 2, 1], ["numpad_period", "number pad .", 0x0514, 0x53, 110, 20.5, 5.25, 1, 1],

        // Keys that a US keyboard has not got
        ["fn", "right fn", 0x050C, -1, -1, 11.25, -1, 1, 1], ["left_fn", "left fn", -1, -1, -1, 1.25, -1, 1, 1],
        ["iso_hash", "#", 0x030D, -1, -1, 12.75, -1, 1, 1], ["iso_backslash", "\\ (iso)", 0x0402, -1, 226, 1.25, -1, 1, 1],
        ["numpad_equals", "number pad =", -1, -1, -1, 21.5, -1, 1, 1],
        ["macro_1", "m1", 0x0100, 0xFFF1, -1, 0, -1, 1, 1], ["macro_2", "m2", 0x0200, 0xFFF2, -1, 0, -1, 1, 1],
        ["macro_3", "m3", 0x0300, 0xFFF3, -1, 0, -1, 1, 1], ["macro_4", "m4", 0x0400, 0xFFF4, -1, 0, -1, 1, 1],
        ["macro_5", "m5", 0x0500, 0xFFF5, -1, 0, -1, 1, 1],
        ["play_pause", "media play/pause", -1, -1, 179, 18.5, -1, 1, 1], ["previous_track", "media previous", -1, -1, 177, 19.5, -1, 1, 1],
        ["next_track", "media next", -1, -1, 176, 20.5, -1, 1, 1], ["stop", "media stop", -1, -1, 178, 21.5, -1, 1, 1],
        ["mute", "media mute", -1, -1, 173, 21.5, -1, 1, 1], ["volume_down", "media volume -", -1, -1, 174, 21.5, -1, 1, 1],
        ["volume_up", "media volume +", -1, -1, 175, 21.5, -1, 1, 1],
    ];
}

/// @ignore {list, find: normalised name -> index, openrgb: OpenRGB name -> index, vk: code -> index, groups}
function __rgb_keys()
{
    static _t = undefined;
    if (!is_undefined(_t)) return _t;
    var _rows = __rgb_key_rows();
    var _n = array_length(_rows);
    _t = { list: array_create(_n), find: {}, openrgb: {}, vk: array_create(256, -1), groups: {} };
    for (var _i = 0; _i < _n; _i++)
    {
        var _r = _rows[_i];
        // The keys a US keyboard hasn't got still need a height for the effects: their neighbours' row, or the top
        var _us = _r[6] >= 0;
        var _y = _us ? _r[6] : ((_r[2] >= 0) ? (_r[2] div 256) + ((_r[2] >= 256) ? 0.25 : 0) : 0);
        _t.list[_i] = { name: _r[0], openrgb: _r[1], razer: _r[2], logitech: _r[3], vk: _r[4], x: _r[5], y: _y, width: _r[7], height: _r[8], us: _us };
        _t.find[$ _r[0]] = _i;
        if (string_length(_r[1]) == 1) _t.find[$ _r[1]] = _i; // "[", "-", ...
        _t.openrgb[$ _r[1]] = _i;
        if (_r[4] >= 0) _t.vk[_r[4]] = _i;
    }
    // Other names for the same keys
    var _more = ["esc", "escape", "control", "left_control", "ctrl", "left_control", "left_ctrl", "left_control", "right_ctrl", "right_control",
        "shift", "left_shift", "alt", "left_alt", "return", "enter", "spacebar", "space", "page_dn", "page_down", "apps", "menu",
        "up_arrow", "up", "down_arrow", "down", "left_arrow", "left", "right_arrow", "right", "win", "left_windows", "caps", "caps_lock",
        "ins", "insert", "del", "delete", "grave", "backtick", "tilde", "backtick", "apostrophe", "quote", "dot", "period", "right_fn", "fn"];
    for (var _i = 0; _i < array_length(_more); _i += 2) _t.find[$ _more[_i]] = _t.find[$ _more[_i + 1]];
    var _led = ["\\ (ansi)", "backslash", "enter (ansi)", "enter", "enter (iso)", "enter", "+", "equals"];
    for (var _i = 0; _i < array_length(_led); _i += 2) _t.openrgb[$ _led[_i]] = _t.find[$ _led[_i + 1]];
    // vk_shift, vk_control and vk_alt: the left ones
    _t.vk[16] = _t.find[$ "left_shift"]; _t.vk[17] = _t.find[$ "left_control"]; _t.vk[18] = _t.find[$ "left_alt"];

    var _g = _t.groups;
    _g[$ "number_row"] = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"];
    _g[$ "function_row"] = ["f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8", "f9", "f10", "f11", "f12"];
    _g[$ "wasd"] = ["w", "a", "s", "d"];
    _g[$ "arrows"] = ["up", "left", "down", "right"];
    _g[$ "letters"] = ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "a", "s", "d", "f", "g", "h", "j", "k", "l", "z", "x", "c", "v", "b", "n", "m"];
    _g[$ "numpad"] = ["num_lock", "numpad_divide", "numpad_multiply", "numpad_minus", "numpad_7", "numpad_8", "numpad_9", "numpad_plus",
        "numpad_4", "numpad_5", "numpad_6", "numpad_1", "numpad_2", "numpad_3", "numpad_enter", "numpad_0", "numpad_period"];
    _g[$ "modifiers"] = ["left_shift", "left_control", "left_windows", "left_alt", "right_alt", "right_windows", "right_control", "right_shift"];
    return _t;
}

/// @ignore The key's index, or -1
function __rgb_key_index(_key)
{
    var _t = __rgb_keys();
    if (is_string(_key))
    {
        var _i = _t.find[$ _key];
        if (is_undefined(_i)) _i = _t.find[$ string_replace_all(string_lower(_key), " ", "_")];
        return _i ?? -1;
    }
    if (is_numeric(_key) && _key >= 0 && _key < 256) return _t.vk[floor(_key)];
    return -1;
}

/// @ignore Any mix of names, vk codes, groups and arrays, as an array of indexes. Unknown ones are reported and left out
function __rgb_key_indexes(_keys, _out = [], _depth = 0)
{
    if (is_array(_keys))
    {
        if (_depth < 4) for (var _i = 0; _i < array_length(_keys); _i++) __rgb_key_indexes(_keys[_i], _out, _depth + 1);
        return _out;
    }
    if (is_string(_keys))
    {
        var _group = __rgb_keys().groups[$ _keys];
        if (!is_undefined(_group)) return __rgb_key_indexes(_group, _out, _depth + 1);
    }
    var _k = __rgb_key_index(_keys);
    if (_k >= 0) array_push(_out, _k);
    else __rgb_error("", "unknown key: " + string(_keys));
    return _out;
}

/// @desc Whether there is a key with that name, character or vk code.
/// @param {String, Real} _key Such as "w", "left_shift", "[" or vk_space
/// @returns {Bool}
function rgb_key_exists(_key)
{
    return __rgb_key_index(_key) >= 0;
}

/// @desc The library's name of a key, for example "escape" for vk_escape.
/// @param {String, Real} _key A name, a character or a vk code
/// @returns {String} "" when there is no such key
function rgb_key_name(_key)
{
    var _k = __rgb_key_index(_key);
    return (_k < 0) ? "" : __rgb_keys().list[_k].name;
}

/// @desc The names of every key.
/// @returns {Array<String>}
function rgb_key_names()
{
    return array_map(__rgb_keys().list, function(_k) { return _k.name; });
}

/// @desc The groups of keys that can be used where a key is asked for: "number_row" (1 to 0), "function_row", "wasd", "arrows",
/// "letters", "numpad", "modifiers", and the ones you add with rgb_key_group_set.
/// @returns {Array<String>}
function rgb_key_groups()
{
    return struct_get_names(__rgb_keys().groups);
}

/// @desc Adds a group of keys, or replaces one: rgb_key_group_set("abilities", ["q", "e", "r", "f"]).
/// @param {String} _name
/// @param {Array} _keys Names or vk codes
function rgb_key_group_set(_name, _keys)
{
    var _list = __rgb_keys().list;
    var _names = [];
    var _i = __rgb_key_indexes(_keys);
    for (var _k = 0; _k < array_length(_i); _k++) array_push(_names, _list[_i[_k]].name);
    __rgb_keys().groups[$ _name] = _names;
}
