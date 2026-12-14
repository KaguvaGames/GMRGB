// GMRGB: the OpenRGB backend. It speaks the OpenRGB SDK protocol (Documentation/OpenRGBSDK.md in OpenRGB's repository) over TCP:
// versions 0 to 5, and 6 when asked for. Written from that document; no code of OpenRGB is in here.
//
// The server never gives lights back by itself, not even when the game disappears. So before the first colour the device's
// data is read again, and what it says (the colours and the active mode) is what is sent at the end, by the game or by the guard.

#region Bytes

/// @ignore What arrived on a socket and has not been understood yet
function __RgbStream() constructor
{
    data = buffer_create(4096, buffer_fixed, 1);
    from = 0; // the first byte that has not been used
    used = 0; // the end of what arrived

    /// Adds the packet of an Async - Networking event
    static append = function(_buffer, _size)
    {
        if (from > 0) // move what is left to the start
        {
            var _left = used - from;
            var _b = buffer_create(max(4096, _left + _size), buffer_fixed, 1);
            if (_left > 0) buffer_copy(data, from, _left, _b, 0);
            buffer_delete(data);
            data = _b;
            from = 0;
            used = _left;
        }
        if (used + _size > buffer_get_size(data)) buffer_resize(data, (used + _size) * 2);
        buffer_copy(_buffer, 0, _size, data, used);
        used += _size;
    }

    static free = function()
    {
        if (data >= 0) buffer_delete(data);
        data = -1;
    }
}

/// @ignore Reads numbers and strings, never past the end. When something doesn't fit, ok becomes false and everything reads as 0
function __RgbReader(_buffer, _from, _end) constructor
{
    data = _buffer;
    at = _from;
    end_at = _end;
    ok = true;

    static take = function(_type, _size)
    {
        if (!ok || at + _size > end_at) { ok = false; return 0; }
        var _v = buffer_peek(data, at, _type);
        at += _size;
        return _v;
    }
    static u16 = function() { return take(buffer_u16, 2); }
    static u32 = function() { return take(buffer_u32, 4); }
    static i32 = function() { return take(buffer_s32, 4); }

    static skip = function(_size)
    {
        if (!ok || _size < 0 || at + _size > end_at) { ok = false; return; }
        at += _size;
    }

    /// u16 length, which counts the 0 at the end, and the characters
    static text = function()
    {
        var _n = u16();
        if (!ok || _n == 0) return "";
        var _at = at;
        skip(_n);
        if (!ok) return "";
        buffer_poke(data, _at + _n - 1, buffer_u8, 0); // it should be there; a string without it would be read too far
        buffer_seek(data, buffer_seek_start, _at);
        return buffer_read(data, buffer_string);
    }
}

#endregion

#region Packets

/// @ignore Adds a packet to a growing buffer. Returns where its data begins, for __rgb_orgb_end
function __rgb_orgb_begin(_b, _device, _packet)
{
    buffer_write(_b, buffer_text, "ORGB");
    buffer_write(_b, buffer_u32, _device);
    buffer_write(_b, buffer_u32, _packet);
    buffer_write(_b, buffer_u32, 0);
    return buffer_tell(_b);
}

/// @ignore Writes the packet's size, and the same number at the start of the data for the packets that repeat it there
function __rgb_orgb_end(_b, _start, _repeated = false)
{
    var _size = buffer_tell(_b) - _start;
    buffer_poke(_b, _start - 4, buffer_u32, _size);
    if (_repeated) buffer_poke(_b, _start, buffer_u32, _size);
}

/// @ignore A packet whose data is one number, or nothing
function __rgb_orgb_number(_b, _device, _packet, _number = undefined)
{
    var _p = __rgb_orgb_begin(_b, _device, _packet);
    if (!is_undefined(_number)) buffer_write(_b, buffer_u32, _number);
    __rgb_orgb_end(_b, _p);
}

/// @ignore RGBCONTROLLER_UPDATELEDS: every colour of a device. A colour is 0x00BBGGRR, as in GameMaker
function __rgb_orgb_colors(_b, _device, _colors)
{
    var _p = __rgb_orgb_begin(_b, _device, 1050);
    var _n = array_length(_colors);
    buffer_write(_b, buffer_u32, 0);
    buffer_write(_b, buffer_u16, _n);
    for (var _i = 0; _i < _n; _i++) buffer_write(_b, buffer_u32, _colors[_i]);
    __rgb_orgb_end(_b, _p, true);
}

/// @ignore RGBCONTROLLER_UPDATEMODE: makes a mode the active one. The server compares the mode's data with its own, so it gets back its very bytes
function __rgb_orgb_mode(_b, _device, _index, _bytes)
{
    var _p = __rgb_orgb_begin(_b, _device, 1101);
    buffer_write(_b, buffer_u32, 0);
    buffer_write(_b, buffer_s32, _index);
    var _raw = buffer_base64_decode(_bytes);
    var _n = buffer_get_size(_raw);
    buffer_seek(_raw, buffer_seek_start, 0);
    repeat (_n) buffer_write(_b, buffer_u8, buffer_read(_raw, buffer_u8));
    buffer_delete(_raw);
    __rgb_orgb_end(_b, _p, true);
}

/// @ignore What gives a device back: its colours, its mode, and the colours again when the mode shows them (changing mode may have cleared them)
function __rgb_orgb_restore(_b, _device, _before)
{
    __rgb_orgb_colors(_b, _device, _before.colors);
    if (_before.mode < 0 || _before.mode >= array_length(_before.modes)) return;
    var _m = _before.modes[_before.mode];
    __rgb_orgb_mode(_b, _device, _before.mode, _m.bytes);
    if (_m.color_mode == 1) __rgb_orgb_colors(_b, _device, _before.colors);
}

/// @ignore One mode of a controller. bytes keeps it as it came, in base64
function __rgb_orgb_read_mode(_r, _protocol)
{
    var _from = _r.at;
    var _m = { name: _r.text(), color_mode: 0, bytes: "" };
    if (_protocol < 6) _r.skip(4);       // value
    _r.skip(4 * 3);                      // flags, slowest and fastest speed
    if (_protocol >= 3) _r.skip(4 * 2);  // lowest and highest brightness
    _r.skip(4 * 3);                      // fewest and most colours, speed
    if (_protocol >= 3) _r.skip(4);      // brightness
    _r.skip(4);                          // direction
    _m.color_mode = _r.u32();            // 0 none, 1 per LED, 2 of the mode, 3 random
    _r.skip(4 * _r.u16());
    if (_r.ok) _m.bytes = buffer_base64_encode(_r.data, _from, _r.at - _from);
    return _m;
}

/// @ignore The data of REQUEST_CONTROLLER_DATA as a struct, or undefined when it is not valid
function __rgb_orgb_read_controller(_r, _protocol)
{
    static _types = ["motherboard", "ram", "gpu", "cooler", "ledstrip", "keyboard", "mouse", "mousemat", "headset", "headset_stand", "gamepad", "light",
        "speaker", "virtual_device", "storage", "case", "microphone", "accessory", "keypad", "laptop", "monitor", "unknown"];
    var _size = _r.end_at - _r.at;
    if (_r.u32() != _size) return undefined;
    var _t = _r.i32();
    var _c = { type: (_t >= 0 && _t < array_length(_types)) ? _types[_t] : "unknown", name: _r.text(), vendor: "", description: "", serial: "",
        location: "", mode: -1, modes: [], zones: [], leds: [], place: [], colors: [] };
    if (_protocol >= 1) _c.vendor = _r.text();
    _c.description = _r.text();
    _r.text();                           // version
    _c.serial = _r.text();
    _c.location = _r.text();

    var _modes = _r.u16();
    _c.mode = _r.i32();
    for (var _i = 0; _i < _modes && _r.ok; _i++) array_push(_c.modes, __rgb_orgb_read_mode(_r, _protocol));

    var _zones = _r.u16();
    var _first = 0;
    for (var _i = 0; _i < _zones && _r.ok; _i++)
    {
        var _z = { name: _r.text(), first: _first, count: 0 };
        _r.skip(4 * 3);                  // type, fewest and most lights
        _z.count = _r.u32();
        if (!_r.ok || _z.count > 65535) { _r.ok = false; break; }
        _first += _z.count;
        // Where each light of the zone is: in a row, or where the zone's map of rows and columns says
        for (var _k = 0; _k < _z.count; _k++) array_push(_c.place, [(_z.count > 1) ? _k / (_z.count - 1) : 0.5, 0]);
        var _matrix = _r.u16();
        if (_matrix >= 8)
        {
            var _end = _r.at + _matrix;
            var _h = _r.u32(), _w = _r.u32();
            if (_r.ok && 8 + 4 * _h * _w == _matrix)
            {
                for (var _y = 0; _y < _h; _y++)
                    for (var _x = 0; _x < _w; _x++)
                    {
                        var _led = _r.u32();
                        if (_led < _z.count) _c.place[_z.first + _led] = [(_x + 0.5) / _w, (_y + 0.5) / _w];
                    }
            }
            if (_r.ok) { _r.at = min(_r.at, _end); _r.skip(_end - _r.at); }
        }
        else _r.skip(_matrix);
        if (_protocol >= 4)
        {
            var _segments = _r.u16();
            for (var _k = 0; _k < _segments && _r.ok; _k++)
            {
                _r.text();
                _r.skip(4 * 3);          // type, start, count
                if (_protocol >= 6) { _r.skip(_r.u16()); _r.skip(4); }
            }
        }
        if (_protocol >= 5) _r.skip(4);  // flags
        if (_protocol >= 6)
        {
            _r.skip(4);                  // active mode of the zone
            var _zm = _r.u16();
            for (var _k = 0; _k < _zm && _r.ok; _k++) __rgb_orgb_read_mode(_r, _protocol);
            _r.text();                   // name to show
        }
        array_push(_c.zones, _z);
    }

    var _leds = _r.u16();
    for (var _i = 0; _i < _leds && _r.ok; _i++)
    {
        array_push(_c.leds, _r.text());
        if (_protocol < 6) _r.skip(4);   // value
    }
    var _n = _r.u16();
    for (var _i = 0; _i < _n && _r.ok; _i++) array_push(_c.colors, _r.u32());
    // What follows (other names, flags, settings) is not needed
    return _r.ok ? _c : undefined;
}

#endregion

/// @ignore
function __RgbOpenRgb() constructor
{
    name = "openrgb";
    state = "searching";

    __socket = -1;
    __connected = false;
    __since = 0;         // when the connection or the last question began
    __next_try = -1;
    __in = undefined;
    __out = buffer_create(4096, buffer_grow, 1);
    __protocol = -1;     // -1: not agreed yet
    __waiting = 0;       // questions without an answer
    __alive = 0;         // when the server last said something
    __list = undefined;  // the list being received: { ids, got, left }
    __again = false;     // the list changed while it was being received
    __devices = [];      // ours, in the server's order
    __kept = {};         // devices the game held when the connection broke: key -> { before, sent }

    static tick = function(_now)
    {
        if (__socket < 0)
        {
            if (__next_try < 0 || _now >= __next_try) __connect(_now);
            return;
        }
        if (!__connected)
        {
            if (_now - __since > 5000) __lost("no answer");
            return;
        }
        if (__protocol < 0)
        {
            // A server of protocol 0 doesn't know the question
            if (_now - __since > 1500) __agreed(0);
            return;
        }
        if (__waiting > 0 && _now - __alive > 8000) { __lost("it stopped answering"); return; }
        if (__waiting == 0 && _now - __alive > 5000) __ask_count(); // still there? Also finds a list that changed
    }

    static __connect = function(_now)
    {
        var _o = __rgb().opt;
        __next_try = _now + _o.retry_seconds * 1000;
        __socket = network_create_socket(network_socket_tcp);
        if (__socket < 0) return;
        __since = _now;
        __connected = false;
        __in = new __RgbStream();
        network_connect_raw_async(__socket, _o.openrgb_host, _o.openrgb_port);
    }

    /// Sends __out and empties it
    static __send = function()
    {
        var _n = buffer_tell(__out);
        var _ok = __connected && network_send_raw(__socket, __out, _n) >= 0;
        buffer_seek(__out, buffer_seek_start, 0);
        return _ok;
    }

    static __ask_count = function()
    {
        __rgb_orgb_number(__out, 0, 0);
        __waiting++;
        __alive = __rgb().now;
        if (!__send()) __lost("the connection broke");
    }

    static __ask_controller = function(_id)
    {
        if (__protocol == 0) __rgb_orgb_number(__out, _id, 1);
        else __rgb_orgb_number(__out, _id, 1, __protocol);
        __waiting++;
    }

    static on_async = function()
    {
        if (__socket < 0) return;
        var _type = async_load[? "type"];
        if (async_load[? "id"] != __socket && async_load[? "socket"] != __socket) return;
        if (_type == network_type_non_blocking_connect)
        {
            if (!async_load[? "succeeded"]) { __lost(""); return; }
            __connected = true;
            __since = __rgb().now;
            __alive = __since;
            state = "connecting";
            __rgb_orgb_number(__out, 0, 40, clamp(__rgb().opt.openrgb_protocol, 0, 6));
            var _p = __rgb_orgb_begin(__out, 0, 50);
            buffer_write(__out, buffer_string, __rgb().opt.name);
            __rgb_orgb_end(__out, _p);
            if (!__send()) __lost("the connection broke");
        }
        else if (_type == network_type_disconnect) __lost("it closed the connection");
        else if (_type == network_type_data)
        {
            if (async_load[? "size"] <= 0) { __lost("it closed the connection"); return; }
            __alive = __rgb().now;
            __in.append(async_load[? "buffer"], async_load[? "size"]);
            for (var _limit = 0; _limit < 10000 && __socket >= 0; _limit++) if (!__take_packet()) break;
        }
    }

    /// Understands one packet. Returns false when there isn't a whole one
    static __take_packet = function()
    {
        var _b = __in.data, _at = __in.from;
        if (__in.used - _at < 16) return false;
        if (buffer_peek(_b, _at, buffer_u32) != 0x4247524F) { __lost("what answers is not OpenRGB"); return false; } // "ORGB"
        var _device = buffer_peek(_b, _at + 4, buffer_u32);
        var _packet = buffer_peek(_b, _at + 8, buffer_u32);
        var _size = buffer_peek(_b, _at + 12, buffer_u32);
        if (_size > 8 * 1024 * 1024) { __lost("a packet is too big"); return false; }
        if (__in.used - _at < 16 + _size) return false;
        __in.from += 16 + _size;
        var _r = new __RgbReader(_b, _at + 16, _at + 16 + _size);
        switch (_packet)
        {
            case 40:
                if (__protocol < 0) __agreed(min(_r.u32(), clamp(__rgb().opt.openrgb_protocol, 0, 6)));
                break;
            case 0:
                __waiting = max(0, __waiting - 1);
                __got_count(_r);
                break;
            case 1:
                __waiting = max(0, __waiting - 1);
                __got_controller(_device, __rgb_orgb_read_controller(_r, __protocol));
                break;
            case 100: // the devices changed: read them all again
                if (__protocol < 0) break;
                if (!is_undefined(__list)) __again = true;
                else __ask_list();
                break;
        }
        return true;
    }

    static __agreed = function(_protocol)
    {
        __protocol = _protocol;
        __ask_list();
    }

    static __ask_list = function()
    {
        __list = { ids: undefined, got: {}, left: 0 };
        __again = false;
        __ask_count();
    }

    static __got_count = function(_r)
    {
        var _n = _r.u32();
        var _ids = [];
        // Before version 6 devices are numbered from 0; since then each has an id of its own
        for (var _i = 0; _i < min(_n, 1000); _i++) array_push(_ids, (__protocol >= 6) ? _r.u32() : _i);
        if (!_r.ok) { __lost("a packet is not valid"); return; }
        if (is_undefined(__list))
        {
            // The answer to "still there?"
            var _same = array_length(_ids) == array_length(__devices);
            if (!_same) __ask_list();
            return;
        }
        if (!is_undefined(__list.ids)) return;
        __list.ids = _ids;
        __list.left = array_length(_ids);
        if (__list.left == 0) { __got_list(); return; }
        for (var _i = 0; _i < array_length(_ids); _i++) __ask_controller(_ids[_i]);
        if (!__send()) __lost("the connection broke");
    }

    static __got_controller = function(_id, _c)
    {
        if (!is_undefined(__list))
        {
            if (is_undefined(__list.ids) || struct_exists(__list.got, string(_id))) return;
            __list.got[$ string(_id)] = _c ?? 0;
            __list.left--;
            if (__list.left <= 0) __got_list();
            return;
        }
        for (var _i = 0; _i < array_length(__devices); _i++)
        {
            var _dev = __devices[_i];
            if (_dev.__id != _id || !_dev.__taking) continue;
            _dev.__taking = false;
            if (is_undefined(_c) || array_length(_c.leds) != _dev.led_count) { __ask_list(); return; }
            _dev.__before = { colors: _c.colors, mode: _c.mode, modes: _c.modes };
            // After a broken connection the device may still show the game's colours. Those are not the ones to give back
            var _kept = __kept[$ _dev.__key];
            if (!is_undefined(_kept))
            {
                if (_c.mode == _dev.__mode && !is_undefined(_kept.sent) && array_equals(_c.colors, _kept.sent)) _dev.__before = _kept.before;
                struct_remove(__kept, _dev.__key);
            }
            __hold(_dev);
            return;
        }
    }

    /// The whole list is here: make the devices, keeping the ones that were already known
    static __got_list = function()
    {
        var _s = __rgb();
        var _old = __devices;
        var _l = __list;
        __list = undefined;
        __devices = [];
        for (var _i = 0; _i < array_length(_l.ids); _i++)
        {
            var _c = _l.got[$ string(_l.ids[_i])];
            if (!is_struct(_c))
            {
                __rgb_error(name, "the data of device " + string(_i) + " can't be read");
                _c = { type: "unknown", name: "?", vendor: "", description: "", serial: "", location: "", mode: -1, modes: [], zones: [], leds: [], place: [], colors: [] };
            }
            var _key = _c.type + "\n" + _c.name + "\n" + _c.serial + "\n" + _c.location;
            var _dev = undefined;
            for (var _k = 0; _k < array_length(_old); _k++)
            {
                if (_old[_k].__key != _key || !array_equals(_old[_k].led_names, _c.leds)) continue;
                _dev = _old[_k];
                array_delete(_old, _k, 1);
                break;
            }
            if (is_undefined(_dev)) _dev = __new_device(_key, _c);
            _dev.__id = _l.ids[_i];
            _dev.__taking = false;
            _dev.__modes = _c.modes;
            array_push(__devices, _dev);
        }
        var _others = array_filter(_s.devices, function(_d) { return _d.backend != "openrgb"; });
        _s.devices = __devices;
        for (var _i = 0; _i < array_length(_others); _i++) _s.devices = array_concat(_s.devices, [_others[_i]]);
        __devices = array_concat(__devices, []); // not the same array as the library's
        // The ones the game was holding: the server may have made them anew, so hold them again
        for (var _i = 0; _i < array_length(__devices); _i++) if (__devices[_i].active) __hold(__devices[_i]);
        __leave_with_guard();
        if (state != "ready")
        {
            state = "ready";
            __rgb_event(RgbEvent.BackendReady, name, "OpenRGB, protocol " + string(__protocol));
        }
        __rgb_event(RgbEvent.DevicesChanged, name, string(array_length(__devices)) + " devices");
        if (__again && __socket >= 0) __ask_list();
    }

    static __new_device = function(_key, _c)
    {
        var _dev = new RgbDevice(name, _c.type, _c.name, _c.leds);
        _dev.vendor = _c.vendor;
        _dev.zones = _c.zones;
        _dev.__owner = self;
        _dev.__key = _key;
        _dev.__id = 0;
        _dev.__before = undefined;
        _dev.__modes = _c.modes;
        _dev.__taking = false;
        // The mode in which the game may set the colours
        _dev.__mode = -1;
        var _allowed = __rgb().opt.openrgb_modes;
        for (var _a = 0; _a < array_length(_allowed) && _dev.__mode < 0; _a++)
            for (var _i = 0; _i < array_length(_c.modes); _i++)
                if (_c.modes[_i].name == _allowed[_a] && _dev.__mode < 0) _dev.__mode = _i;
        _dev.controllable = _dev.__mode >= 0 && _dev.led_count > 0;
        var _keys = __rgb_keys().openrgb;
        for (var _i = 0; _i < _dev.led_count; _i++)
            if (string_pos("Key: ", _c.leds[_i]) == 1) _dev.__keys[_i] = _keys[$ string_lower(string_delete(_c.leds[_i], 1, 5))] ?? -1;
        _dev.__lay_out((array_length(_c.place) == _dev.led_count) ? _c.place : undefined);
        return _dev;
    }

    /// The library wants this device: read what it shows now, to be able to give it back
    static take = function(_dev)
    {
        if (__socket < 0 || _dev.active || _dev.__taking) return;
        _dev.__taking = true;
        __ask_controller(_dev.__id);
        if (!__send()) __lost("the connection broke");
    }

    static __hold = function(_dev)
    {
        if (_dev.__mode >= array_length(_dev.__modes)) return;
        __rgb_orgb_mode(__out, _dev.__id, _dev.__mode, _dev.__modes[_dev.__mode].bytes);
        if (!__send()) { __lost("the connection broke"); return; }
        _dev.active = true;
        _dev.__sent = undefined;
        __leave_with_guard();
    }

    static show = function(_dev)
    {
        __rgb_orgb_colors(__out, _dev.__id, _dev.__out);
        if (__send()) return true;
        __lost("the connection broke");
        return false;
    }

    static give_back = function(_dev)
    {
        _dev.__taking = false;
        if (!_dev.active) return;
        _dev.active = false;
        __rgb_orgb_restore(__out, _dev.__id, _dev.__before);
        if (!__send()) { __lost("the connection broke"); return; }
        __leave_with_guard();
    }

    /// A whole conversation of its own for the guard, which only sends: the version, then every device the game holds
    static __leave_with_guard = function()
    {
        var _b = buffer_create(4096, buffer_grow, 1);
        var _n = 0;
        if (__protocol > 0) __rgb_orgb_number(_b, 0, 40, __protocol);
        for (var _i = 0; _i < array_length(__devices); _i++)
        {
            if (!__devices[_i].active) continue;
            __rgb_orgb_restore(_b, __devices[_i].__id, __devices[_i].__before);
            _n++;
        }
        var _o = __rgb().opt;
        __rgb_guard_set(0, _o.openrgb_host, _o.openrgb_port, _b, (_n > 0) ? buffer_tell(_b) : 0);
        buffer_delete(_b);
    }

    static __close = function()
    {
        if (__socket >= 0) network_destroy(__socket);
        if (!is_undefined(__in)) __in.free();
        __in = undefined;
        __socket = -1;
        __connected = false;
        __protocol = -1;
        __waiting = 0;
        __list = undefined;
        buffer_seek(__out, buffer_seek_start, 0);
    }

    static __lost = function(_why)
    {
        var _was = state;
        // The guard keeps what it has: if the game ends now, it is the one that can still give the lights back
        for (var _i = 0; _i < array_length(__devices); _i++)
            if (__devices[_i].active) __kept[$ __devices[_i].__key] = { before: __devices[_i].__before, sent: __devices[_i].__sent };
        __close();
        state = "searching";
        __next_try = __rgb().now + __rgb().opt.retry_seconds * 1000;
        __devices = [];
        var _s = __rgb();
        _s.devices = array_filter(_s.devices, function(_d) { if (_d.backend == "openrgb") _d.active = false; return _d.backend != "openrgb"; });
        if (_was == "searching") return;
        __rgb_event(RgbEvent.BackendLost, name, _why);
        __rgb_event(RgbEvent.DevicesChanged, name, "0 devices");
    }

    static stop = function()
    {
        for (var _i = 0; _i < array_length(__devices); _i++)
        {
            if (!__devices[_i].active) continue;
            __rgb_orgb_restore(__out, __devices[_i].__id, __devices[_i].__before);
            __devices[_i].active = false;
        }
        var _sent = __connected && (buffer_tell(__out) == 0 || __send());
        if (_sent)
        {
            __rgb_close_later(__socket);
            __socket = -1;
        }
        __devices = [];
        if (_sent) __leave_with_guard(); // nothing is left for it. Without a connection it still has to do it
        __close();
        buffer_delete(__out);
        state = "off";
    }
}
