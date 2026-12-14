// GMRGB: RGB keyboards, mice and other lights from GameMaker, through OpenRGB, Razer Chroma and Logitech's SDK.
//
//     rgb_start({ name: "My Game" });                        // once, at the start of the game
//     rgb_set_keys("wasd", c_aqua);                          // paint: it stays until you clear it
//     hp_bar = rgb_effect_bar("number_row", 1, { color_full: c_lime, color_low: c_red });
//     hp_bar.value = hp / hp_max;                            // an effect's fields can be changed at any time
//
// A device is taken over when something is painted on it and given back, as it was, when nothing is left on it, when the
// game ends and when it crashes. Painting before a device is found, or without any, is fine.
// README.md says what the player needs; docs/GUIDE.md explains layers and effects.

#macro RGB_VERSION "0.1.0"

/// How a layer joins the ones below it
enum RgbBlend
{
    Normal = 0,   // Covers what is below, as much as its alpha says
    Add = 1,      // Adds its light
    Multiply = 2, // Darkens and tints what is below
    Max = 3       // Whichever is brighter, for each of red, green and blue
}

/// What the on_event function of rgb_start is told about
enum RgbEvent
{
    BackendReady = 0,   // A lighting program answered
    BackendLost = 1,    // It stopped answering. It is tried again by itself
    DevicesChanged = 2, // The list of devices is another one
    Error = 3           // Something was refused; the message says what
}

/// @ignore
function __rgb()
{
    static _s = {
        running: false, opt: undefined, backends: [], devices: [], layers: [], main: undefined, next_uid: 1, now: 0,
        last_frame: -1000000, ticker: undefined, brightness: 1, paused: false, guard: false, guard_failed: false, last_error: "",
        lc: [], la: [] // scratch: one layer's colours and alphas
    };
    return _s;
}

#region Start and stop

/// @desc Starts looking for lighting programs, and keeps looking: the player may open one later. Changes no light by itself.
/// The options, all of which can be left out, are in docs/GUIDE.md: name, description, author, contact, backends, fps, brightness,
/// retry_seconds, release_ms, guard, on_event, openrgb_host, openrgb_port, openrgb_protocol, openrgb_modes, chroma_host, chroma_port
/// and logitech_dll.
/// @param {Struct} _options
function rgb_start(_options = {})
{
    var _s = __rgb();
    if (_s.running) rgb_stop();
    var _o = {
        name: "", description: "", author: "", contact: "", // who is asking, for the programs that show it
        backends: undefined,      // array of "openrgb", "chroma" and "logitech"; undefined: the ones that make sense here
        fps: 30,                  // the most frames sent per second
        brightness: 1,
        retry_seconds: 10,        // between two tries to reach a program
        release_ms: 500,          // how long a device is kept after the last thing painted on it went away
        guard: true,              // a small helper process gives the lights back if the game crashes
        on_event: undefined,      // function(type, backend, message)
        openrgb_host: "127.0.0.1", openrgb_port: 6742, openrgb_protocol: 5,
        openrgb_modes: ["Direct"], // the modes the game may use to set colours
        chroma_host: "127.0.0.1", chroma_port: 54235,
        logitech_dll: "",         // full path of the DLL that you supply
    };
    _s.opt = _o;
    _o.on_event = _options[$ "on_event"]; // first, to hear about the others
    var _names = struct_get_names(_options);
    for (var _i = 0; _i < array_length(_names); _i++)
    {
        if (!struct_exists(_o, _names[_i])) __rgb_error("", "rgb_start has no option called " + _names[_i]);
        else _o[$ _names[_i]] = _options[$ _names[_i]];
    }
    if (_o.name == "") _o.name = game_display_name;
    if (_o.description == "") _o.description = _o.name;
    if (_o.author == "") _o.author = _o.name;
    if (_o.contact == "") _o.contact = "none";
    if (is_undefined(_o.backends))
    {
        _o.backends = ["openrgb"];
        if (os_type == os_windows) array_push(_o.backends, "chroma");
        if (_o.logitech_dll != "") array_push(_o.backends, "logitech");
    }
    _s.now = current_time;
    _s.brightness = clamp(_o.brightness, 0, 1);
    _s.paused = false;
    _s.guard = false;
    _s.guard_failed = false;
    _s.last_frame = -1000000;
    _s.running = true;
    _s.backends = [];
    for (var _i = 0; _i < array_length(_o.backends); _i++)
    {
        switch (_o.backends[_i])
        {
            case "openrgb": array_push(_s.backends, new __RgbOpenRgb()); break;
            case "chroma": array_push(_s.backends, new __RgbChroma()); break;
            case "logitech": array_push(_s.backends, new __RgbLogitech()); break;
            default: __rgb_error("", "unknown backend: " + string(_o.backends[_i]));
        }
    }
    if (is_undefined(_s.ticker))
        _s.ticker = time_source_create(time_source_global, 1, time_source_units_frames, function() { __rgb_tick(current_time); }, [], -1);
    time_source_start(_s.ticker);
    __rgb_helper();
}

/// @desc Gives every light back and closes the connections. Called by itself at the end of the game. What was painted stays
/// in the layers: after another rgb_start it comes back.
function rgb_stop()
{
    var _s = __rgb();
    if (!_s.running) return;
    for (var _i = 0; _i < array_length(_s.backends); _i++) _s.backends[_i].stop();
    if (_s.guard) rgb_native_guard_stop(true); // sends whatever the backends left for it, and ends
    _s.guard = false;
    _s.running = false;
    time_source_stop(_s.ticker);
    _s.backends = [];
    _s.devices = array_filter(_s.devices, function(_d) { return _d.backend == "virtual"; });
    with (obj_gmrgb) instance_destroy();
}

/// @desc Whether rgb_start was called.
/// @returns {Bool}
function rgb_is_running()
{
    return __rgb().running;
}

/// @desc Gives the lights back for now, for example when the game's window loses focus. What is painted is kept.
function rgb_pause()
{
    __rgb().paused = true;
}

/// @desc Takes the lights again after rgb_pause.
function rgb_resume()
{
    __rgb().paused = false;
}

/// @desc How bright everything is, from 0 to 1. For the game's options screen.
/// @param {Real} _brightness
function rgb_set_brightness(_brightness)
{
    __rgb().brightness = clamp(_brightness, 0, 1);
}

/// @desc What a lighting program is doing: "off" (not used), "searching" (it doesn't answer: not installed or not running),
/// "connecting" or "ready".
/// @param {String} _backend "openrgb", "chroma" or "logitech"
/// @returns {String}
function rgb_backend_state(_backend)
{
    var _b = __rgb().backends;
    for (var _i = 0; _i < array_length(_b); _i++) if (_b[_i].name == _backend) return _b[_i].state;
    return "off";
}

/// @desc The last thing that went wrong, or "".
/// @returns {String}
function rgb_last_error()
{
    return __rgb().last_error;
}

/// @ignore
function __rgb_event(_type, _backend, _message)
{
    var _o = __rgb().opt;
    if (is_undefined(_o) || is_undefined(_o.on_event)) return;
    var _f = _o.on_event;
    _f(_type, _backend, _message);
}

/// @ignore
function __rgb_error(_backend, _message)
{
    __rgb().last_error = _message;
    show_debug_message("GMRGB: " + ((_backend == "") ? "" : _backend + ": ") + _message);
    __rgb_event(RgbEvent.Error, _backend, _message);
}

/// @ignore The object that receives the network events. Games that deactivate or destroy everything get it back here
function __rgb_helper()
{
    if (instance_exists(obj_gmrgb)) return;
    instance_activate_object(obj_gmrgb);
    if (!instance_exists(obj_gmrgb)) instance_create_depth(0, 0, 0, obj_gmrgb);
}

/// @ignore
function __rgb_async()
{
    var _b = __rgb().backends;
    for (var _i = 0; _i < array_length(_b); _i++) _b[_i].on_async();
}

#endregion

#region Devices

/// @ignore A device. The fields without "__" are for reading
function RgbDevice(_backend, _type, _name, _led_names) constructor
{
    uid = __rgb().next_uid++;       // A number of its own while the game runs
    backend = _backend;             // "openrgb", "chroma", "logitech" or "virtual"
    type = _type;                   // "keyboard", "mouse", "mousemat", "headset", "keypad", "light", "motherboard", ...
    name = _name;                   // For example "Razer BlackWidow"
    vendor = "";                    // Who made it, when known
    controllable = true;            // false: the game may not set its colours (see openrgb_modes in rgb_start)
    led_names = _led_names;         // The name of every light
    led_count = array_length(_led_names); // How many lights it has
    zones = [];                     // Its parts: structs with name, first and count
    active = false;                 // Whether the game holds it now

    __owner = undefined;
    __keys = array_create(led_count, -1); // key index of each light
    __x = array_create(led_count, 0);     // place of each light, 0 to 1 from left to right; y in the same unit
    __y = array_create(led_count, 0);
    __led_of_key = {};
    __out = array_create(led_count, c_black);
    __sent = undefined;
    __covered = -1000000; // when something was last painted on it
    __want = false;

    /// Places the lights: keys where they are on a keyboard, the others where _place says, or in a row
    static __lay_out = function(_place = undefined)
    {
        var _list = __rgb_keys().list;
        for (var _i = 0; _i < led_count; _i++)
        {
            var _k = __keys[_i];
            if (_k >= 0)
            {
                var _d = _list[_k];
                __x[_i] = (_d.x + _d.width / 2) / 22.5;
                __y[_i] = (_d.y + 0.5) / 22.5;
                if (!struct_exists(__led_of_key, string(_k))) __led_of_key[$ string(_k)] = _i;
            }
            else if (!is_undefined(_place) && is_array(_place[_i])) { __x[_i] = _place[_i][0]; __y[_i] = _place[_i][1]; }
            else __x[_i] = (led_count > 1) ? _i / (led_count - 1) : 0.5;
        }
    }
}

/// @desc The devices found, controllable or not, and the virtual ones. Each is an RgbDevice struct with uid, backend, type, name, vendor,
/// controllable, led_names, led_count, zones and active.
/// With Razer Chroma the six kinds of device are always listed: its service can't tell which ones are plugged in.
/// @param {String} _type Only this type ("keyboard", "mouse", ...); "" for all
/// @returns {Array<Struct.RgbDevice>}
function rgb_devices(_type = "")
{
    var _out = [];
    var _d = __rgb().devices;
    for (var _i = 0; _i < array_length(_d); _i++) if (_type == "" || _d[_i].type == _type) array_push(_out, _d[_i]);
    return _out;
}

/// @desc Adds a device that is only in the game, with the same colours a real one would get: for an on-screen keyboard, or to
/// work without hardware. See rgb_draw_keyboard.
/// @param {String} _type "keyboard" has every key; for any other type give the number of lights
/// @param {Real} _leds Number of lights, when it isn't a keyboard
/// @returns {Struct.RgbDevice}
function rgb_virtual_add(_type = "keyboard", _leds = 1)
{
    var _names = [];
    var _list = __rgb_keys().list;
    if (_type == "keyboard") _names = array_map(_list, function(_k) { return _k.name; });
    else for (var _i = 0; _i < _leds; _i++) array_push(_names, "LED " + string(_i + 1));
    var _d = new RgbDevice("virtual", _type, "Virtual " + _type, _names);
    if (_type == "keyboard") for (var _i = 0; _i < array_length(_list); _i++) _d.__keys[_i] = _i;
    _d.__lay_out();
    array_push(__rgb().devices, _d);
    return _d;
}

/// @desc Removes a device made with rgb_virtual_add.
/// @param {Struct.RgbDevice} _device
function rgb_virtual_remove(_device)
{
    var _d = __rgb().devices;
    for (var _i = array_length(_d) - 1; _i >= 0; _i--) if (_d[_i].uid == _device.uid && _d[_i].backend == "virtual") array_delete(_d, _i, 1);
}

/// @desc The colour a light of a device has now.
/// @param {Struct.RgbDevice} _device
/// @param {Real} _led From 0 to led_count - 1
/// @returns {Constant.Color}
function rgb_device_color(_device, _led)
{
    return (_led >= 0 && _led < _device.led_count) ? _device.__out[_led] : c_black;
}

/// @desc The colour a key has now on a device.
/// @param {Struct.RgbDevice} _device
/// @param {String, Real} _key
/// @returns {Constant.Color} undefined when the device hasn't got that key
function rgb_device_key_color(_device, _key)
{
    var _led = _device.__led_of_key[$ string(__rgb_key_index(_key))];
    return is_undefined(_led) ? undefined : _device.__out[_led];
}

#endregion

#region Layers and painting

/// @ignore
function __rgb_no_paint()
{
    return { all: undefined, types: {}, devices: {}, zones: {}, keys: {}, leds: {} };
}

/// @ignore Made by rgb_layer_create
function RgbLayer(_priority, _blend, _opacity) constructor
{
    priority = _priority; // change it with rgb_layer_set_priority
    blend = _blend;       // RgbBlend
    opacity = _opacity;   // 0 to 1
    visible = true;
    __order = __rgb().next_uid++;
    __version = 0;
    __paint = __rgb_no_paint();
    __empty = true;
    __cache = {};         // device uid -> { version, c, a }
    __effects = [];

    static __touch = function() { __version++; __empty = false; }

    /// What is painted on a device: the colours and alphas of its lights, the most specific paint last
    static __painted = function(_dev)
    {
        var _id = string(_dev.uid);
        var _c = __cache[$ _id];
        if (!is_undefined(_c) && _c.version == __version) return _c;
        var _n = _dev.led_count;
        _c = { version: __version, c: array_create(_n, 0), a: array_create(_n, 0) };
        __cache[$ _id] = _c;
        var _cc = _c.c;
        var _ca = _c.a;
        var _wide = [__paint.all, __paint.types[$ _dev.type], __paint.devices[$ _id]];
        for (var _w = 0; _w < 3; _w++)
        {
            var _p = _wide[_w];
            if (is_undefined(_p)) continue;
            for (var _i = 0; _i < _n; _i++) { _cc[@ _i] = _p[0]; _ca[@ _i] = _p[1]; }
        }
        for (var _z = 0; _z < array_length(_dev.zones); _z++)
        {
            var _p = __paint.zones[$ _id + ":" + string(_z)];
            if (is_undefined(_p)) continue;
            var _end = min(_n, _dev.zones[_z].first + _dev.zones[_z].count);
            for (var _i = _dev.zones[_z].first; _i < _end; _i++) { _cc[@ _i] = _p[0]; _ca[@ _i] = _p[1]; }
        }
        for (var _i = 0; _i < _n; _i++)
        {
            var _p = (_dev.__keys[_i] >= 0) ? __paint.keys[$ string(_dev.__keys[_i])] : undefined;
            if (!is_undefined(_p)) { _cc[@ _i] = _p[0]; _ca[@ _i] = _p[1]; }
            _p = __paint.leds[$ _id + ":" + string(_i)];
            if (!is_undefined(_p)) { _cc[@ _i] = _p[0]; _ca[@ _i] = _p[1]; }
        }
        return _c;
    }
}

/// @desc A new layer. Layers are stacked: higher priorities cover lower ones, and of two equal ones the newer is on top.
/// Everything that is painted without naming a layer goes to the first one, with priority 0.
/// @param {Real} _priority
/// @param {Enum.RgbBlend} _blend
/// @param {Real} _opacity 0 to 1
/// @returns {Struct.RgbLayer} With the fields blend, opacity and visible, which can be changed at any time
function rgb_layer_create(_priority = 0, _blend = RgbBlend.Normal, _opacity = 1)
{
    rgb_layer_main(); // the first one is always there, and older
    var _l = new RgbLayer(_priority, _blend, _opacity);
    array_push(__rgb().layers, _l);
    __rgb_sort_layers();
    return _l;
}

/// @desc The first layer, where everything goes that names no other.
/// @returns {Struct.RgbLayer}
function rgb_layer_main()
{
    var _s = __rgb();
    if (is_undefined(_s.main))
    {
        _s.main = new RgbLayer(0, RgbBlend.Normal, 1);
        array_push(_s.layers, _s.main);
    }
    return _s.main;
}

/// @ignore
function __rgb_sort_layers()
{
    array_sort(__rgb().layers, function(_a, _b) { return (_a.priority != _b.priority) ? sign(_a.priority - _b.priority) : sign(_a.__order - _b.__order); });
}

/// @desc Changes a layer's priority.
/// @param {Struct.RgbLayer} _layer
/// @param {Real} _priority
function rgb_layer_set_priority(_layer, _priority)
{
    _layer.priority = _priority;
    __rgb_sort_layers();
}

/// @desc Removes everything painted on a layer and stops its effects.
/// @param {Struct.RgbLayer} _layer The first one when left out
function rgb_layer_clear(_layer = undefined)
{
    var _l = _layer ?? rgb_layer_main();
    for (var _i = 0; _i < array_length(_l.__effects); _i++) _l.__effects[_i].running = false;
    _l.__effects = [];
    _l.__paint = __rgb_no_paint();
    _l.__version++;
    _l.__empty = true;
    _l.__cache = {};
}

/// @desc Removes a layer. The first one is only cleared.
/// @param {Struct.RgbLayer} _layer
function rgb_layer_destroy(_layer)
{
    rgb_layer_clear(_layer);
    var _s = __rgb();
    if (_layer == _s.main) return;
    for (var _i = array_length(_s.layers) - 1; _i >= 0; _i--) if (_s.layers[_i] == _layer) array_delete(_s.layers, _i, 1);
}

/// @desc Paints a key on every keyboard that has it. On a layer the most specific paint wins: a light over a key, over a zone,
/// over a device, over a type, over everything.
/// @param {String, Real} _key A name, a character or a vk code
/// @param {Constant.Color} _color
/// @param {Real} _alpha 0 to 1: how much it covers the layers below
/// @param {Struct.RgbLayer} _layer
function rgb_set_key(_key, _color, _alpha = 1, _layer = undefined)
{
    rgb_set_keys(_key, _color, _alpha, _layer);
}

/// @desc Paints several keys.
/// @param {Array, String} _keys Names, vk codes or groups ("wasd", "number_row"; see rgb_key_groups)
/// @param {Constant.Color} _color
/// @param {Real} _alpha
/// @param {Struct.RgbLayer} _layer
function rgb_set_keys(_keys, _color, _alpha = 1, _layer = undefined)
{
    var _l = _layer ?? rgb_layer_main();
    var _k = __rgb_key_indexes(_keys);
    for (var _i = 0; _i < array_length(_k); _i++) _l.__paint.keys[$ string(_k[_i])] = [_color, clamp(_alpha, 0, 1)];
    if (array_length(_k) > 0) _l.__touch();
}

/// @desc Takes the paint off keys, so that what is below shows again.
/// @param {Array, String, Real} _keys
/// @param {Struct.RgbLayer} _layer
function rgb_clear_keys(_keys, _layer = undefined)
{
    var _l = _layer ?? rgb_layer_main();
    var _k = __rgb_key_indexes(_keys);
    for (var _i = 0; _i < array_length(_k); _i++)
        if (struct_exists(_l.__paint.keys, string(_k[_i]))) struct_remove(_l.__paint.keys, string(_k[_i]));
    _l.__version++;
}

/// @desc Paints every light of every device.
/// @param {Constant.Color} _color
/// @param {Real} _alpha
/// @param {Struct.RgbLayer} _layer
function rgb_set_all(_color, _alpha = 1, _layer = undefined)
{
    var _l = _layer ?? rgb_layer_main();
    _l.__paint.all = [_color, clamp(_alpha, 0, 1)];
    _l.__touch();
}

/// @desc Paints every device of a type.
/// @param {String} _type "keyboard", "mouse", "mousemat", "headset", "keypad", ...
/// @param {Constant.Color} _color
/// @param {Real} _alpha
/// @param {Struct.RgbLayer} _layer
function rgb_set_type(_type, _color, _alpha = 1, _layer = undefined)
{
    var _l = _layer ?? rgb_layer_main();
    _l.__paint.types[$ _type] = [_color, clamp(_alpha, 0, 1)];
    _l.__touch();
}

/// @desc Paints a whole device.
/// @param {Struct.RgbDevice} _device
/// @param {Constant.Color} _color
/// @param {Real} _alpha
/// @param {Struct.RgbLayer} _layer
function rgb_set_device(_device, _color, _alpha = 1, _layer = undefined)
{
    var _l = _layer ?? rgb_layer_main();
    _l.__paint.devices[$ string(_device.uid)] = [_color, clamp(_alpha, 0, 1)];
    _l.__touch();
}

/// @desc Paints a zone of a device.
/// @param {Struct.RgbDevice} _device
/// @param {Real, String} _zone Its place in device.zones, or its name
/// @param {Constant.Color} _color
/// @param {Real} _alpha
/// @param {Struct.RgbLayer} _layer
/// @returns {Bool} false when the device hasn't got it
function rgb_set_zone(_device, _zone, _color, _alpha = 1, _layer = undefined)
{
    var _z = _zone;
    if (is_string(_zone))
    {
        _z = -1;
        for (var _i = 0; _i < array_length(_device.zones); _i++) if (_device.zones[_i].name == _zone) { _z = _i; break; }
    }
    if (_z < 0 || _z >= array_length(_device.zones)) return false;
    var _l = _layer ?? rgb_layer_main();
    _l.__paint.zones[$ string(_device.uid) + ":" + string(_z)] = [_color, clamp(_alpha, 0, 1)];
    _l.__touch();
    return true;
}

/// @desc Paints one light of a device.
/// @param {Struct.RgbDevice} _device
/// @param {Real, String} _led From 0 to led_count - 1, or its name in led_names
/// @param {Constant.Color} _color
/// @param {Real} _alpha
/// @param {Struct.RgbLayer} _layer
/// @returns {Bool} false when the device hasn't got it
function rgb_set_led(_device, _led, _color, _alpha = 1, _layer = undefined)
{
    var _i = is_string(_led) ? array_get_index(_device.led_names, _led) : floor(_led);
    if (_i < 0 || _i >= _device.led_count) return false;
    var _l = _layer ?? rgb_layer_main();
    _l.__paint.leds[$ string(_device.uid) + ":" + string(_i)] = [_color, clamp(_alpha, 0, 1)];
    _l.__touch();
    return true;
}

#endregion

#region Every frame

/// @ignore
function __rgb_tick(_now)
{
    var _s = __rgb();
    if (!_s.running) return;
    _s.now = _now;
    __rgb_helper();
    for (var _i = 0; _i < array_length(_s.backends); _i++) _s.backends[_i].tick(_now);
    // A little early rather than a whole step late: a game at 60 steps a second sends 30 frames, not 20
    if (_now - _s.last_frame < 1000 / max(1, _s.opt.fps) - 4) return;
    _s.last_frame = _now;
    __rgb_frame(_now);
}

/// @ignore Works out every device's colours and sends what changed
function __rgb_frame(_now)
{
    var _s = __rgb();
    for (var _l = 0; _l < array_length(_s.layers); _l++)
    {
        var _e = _s.layers[_l].__effects;
        for (var _i = array_length(_e) - 1; _i >= 0; _i--)
        {
            if (_e[_i].running && (_e[_i].life < 0 || _now - _e[_i].__born < _e[_i].life)) continue;
            _e[_i].running = false;
            array_delete(_e, _i, 1);
        }
    }
    // First what is wanted of every device, and only then taking and giving back: a backend asks whether any other is still wanted
    var _changed = [];
    for (var _d = 0; _d < array_length(_s.devices); _d++)
    {
        var _dev = _s.devices[_d];
        if (__rgb_compose(_dev, _now)) _dev.__covered = _now;
        if (_dev.backend == "virtual") { _dev.active = (_dev.__covered == _now) && !_s.paused; continue; }
        if (!_dev.controllable) continue;
        var _want = !_s.paused && (_dev.__covered == _now || (_dev.__want && _now - _dev.__covered < _s.opt.release_ms));
        if (_want == _dev.__want) continue;
        _dev.__want = _want;
        _dev.__sent = undefined;
        array_push(_changed, _dev);
    }
    for (var _d = 0; _d < array_length(_changed); _d++)
    {
        if (_changed[_d].__want) _changed[_d].__owner.take(_changed[_d]); else _changed[_d].__owner.give_back(_changed[_d]);
    }
    for (var _d = 0; _d < array_length(_s.devices); _d++)
    {
        var _dev = _s.devices[_d];
        if (_dev.backend == "virtual" || !_dev.controllable) continue;
        // With nothing left on it, it keeps its last colours until it is given back, rather than going dark in between
        if (!_dev.active || _dev.__covered != _now) continue;
        if (!is_undefined(_dev.__sent) && array_equals(_dev.__sent, _dev.__out)) continue;
        if (_dev.__owner.show(_dev)) _dev.__sent = variable_clone(_dev.__out);
    }
}

/// @ignore One light of a layer: _color over what the layer already has there
function __rgb_over(_lc, _la, _i, _color, _alpha)
{
    if (_alpha <= 0) return;
    var _a = _alpha + _la[_i] * (1 - _alpha);
    _lc[@ _i] = (_alpha >= _a) ? _color : merge_color(_lc[_i], _color, _alpha / _a);
    _la[@ _i] = _a;
}

/// @ignore Fills _dev.__out. Returns whether anything is painted on the device
function __rgb_compose(_dev, _now)
{
    var _s = __rgb();
    var _n = _dev.led_count;
    var _out = _dev.__out;
    var _any = false;
    for (var _i = 0; _i < _n; _i++) _out[@ _i] = c_black;
    for (var _l = 0; _l < array_length(_s.layers); _l++)
    {
        var _layer = _s.layers[_l];
        var _effects = _layer.__effects;
        var _count = array_length(_effects);
        if (!_layer.visible || _layer.opacity <= 0 || (_layer.__empty && _count == 0)) continue;
        var _p = _layer.__painted(_dev);
        var _lc = _p.c;
        var _la = _p.a;
        if (_count > 0)
        {
            if (array_length(_s.lc) < _n) { _s.lc = array_create(_n, 0); _s.la = array_create(_n, 0); }
            array_copy(_s.lc, 0, _lc, 0, _n);
            array_copy(_s.la, 0, _la, 0, _n);
            _lc = _s.lc;
            _la = _s.la;
            for (var _e = 0; _e < _count; _e++) if (_effects[_e].__is_for(_dev)) _effects[_e].__draw(_dev, _lc, _la, _now - _effects[_e].__born);
        }
        var _blend = _layer.blend;
        for (var _i = 0; _i < _n; _i++)
        {
            var _a = min(1, _la[_i] * _layer.opacity);
            if (_a <= 0) continue;
            _any = true;
            var _c = _lc[_i];
            if (_blend == RgbBlend.Normal)
            {
                _out[@ _i] = (_a >= 1) ? _c : merge_color(_out[_i], _c, _a);
                continue;
            }
            var _o = _out[_i];
            var _r = color_get_red(_c), _g = color_get_green(_c), _b = color_get_blue(_c);
            var _or = color_get_red(_o), _og = color_get_green(_o), _ob = color_get_blue(_o);
            if (_blend == RgbBlend.Add) _out[@ _i] = make_color_rgb(min(255, _or + round(_r * _a)), min(255, _og + round(_g * _a)), min(255, _ob + round(_b * _a)));
            else if (_blend == RgbBlend.Multiply) _out[@ _i] = make_color_rgb(round(_or * lerp(1, _r / 255, _a)), round(_og * lerp(1, _g / 255, _a)), round(_ob * lerp(1, _b / 255, _a)));
            else _out[@ _i] = make_color_rgb(max(_or, round(_r * _a)), max(_og, round(_g * _a)), max(_ob, round(_b * _a)));
        }
    }
    if (_s.brightness < 1 && _any)
    {
        for (var _i = 0; _i < _n; _i++)
        {
            var _o = _out[_i];
            _out[@ _i] = make_color_rgb(round(color_get_red(_o) * _s.brightness), round(color_get_green(_o) * _s.brightness), round(color_get_blue(_o) * _s.brightness));
        }
    }
    return _any;
}

#endregion

/// @ignore Closes a socket whose last bytes must arrive. network_destroy throws away what was sent just before it, so it waits a
/// second; when the game is ending there is no such second, and the system closes the socket after sending everything
function __rgb_close_later(_socket)
{
    call_later(1, time_source_units_seconds, method({ s: _socket }, function() { network_destroy(s); }));
}

#region The guard

/// @ignore Whether the native part is there: Windows, macOS and Linux
function __rgb_has_native()
{
    return extension_exists("GMRGB") && (os_type == os_windows || os_type == os_macosx || os_type == os_linux);
}

/// @ignore Leaves _buffer with the guard, to be sent to that address if the game dies. Size 0: nothing to send any more.
/// Returns whether the guard has it
function __rgb_guard_set(_slot, _host, _port, _buffer, _size)
{
    var _s = __rgb();
    if (!_s.guard)
    {
        if (_size <= 0 || !_s.opt.guard || _s.guard_failed || !__rgb_has_native()) return false;
        _s.guard = rgb_native_guard_start(); // only now: a game that never holds a light never starts it
        if (!_s.guard)
        {
            _s.guard_failed = true;
            __rgb_error("", "the crash guard didn't start: " + rgb_native_last_error());
            return false;
        }
    }
    return rgb_native_guard_set(_slot, _host, _port, _buffer, _size);
}

#endregion
