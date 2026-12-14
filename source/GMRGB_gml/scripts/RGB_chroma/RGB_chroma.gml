// GMRGB: the Razer Chroma backend. Razer's program (Synapse, or the Chroma app) runs a REST service on the player's computer; this
// speaks to it as Razer's "Chroma SDK REST" pages describe. Nothing of Razer's is in here.
//
// A session is opened when the first device is held, and closed when none is. Closing it gives the lights back, and Razer's
// service closes it by itself 15 seconds after the last heartbeat, so a dead game never keeps them.

/// @ignore A small HTTP 1.1 client that keeps its connection. One request at a time; the others wait in line.
/// GameMaker's http_request would do, but at the end of the game there is no time left to wait for it
function __RgbHttp(_host, _port, _on_reply) constructor
{
    host = _host;
    port = _port;
    on_reply = _on_reply; // function(tag, status, body); status 0: no answer
    queue = [];           // { tag, text }
    __socket = -1;
    __connected = false;
    __busy = undefined;   // the request that was sent
    __since = 0;
    __in = undefined;
    __fresh = false;      // nothing was answered yet on this connection

    static request = function(_tag, _method, _path, _body = undefined)
    {
        array_push(queue, { tag: _tag, text: __text(_method, _path, _body) });
        __next();
    }

    /// Razer's service is found by this name, so the header says localhost whatever the address is
    static __text = function(_method, _path, _body, _last = false)
    {
        var _t = _method + " " + _path + " HTTP/1.1\r\nHost: localhost:" + string(port) + "\r\n";
        if (_last) _t += "Connection: close\r\n";
        if (!is_undefined(_body)) _t += "Content-Type: application/json\r\nContent-Length: " + string(string_byte_length(_body)) + "\r\n";
        return _t + "\r\n" + (_body ?? "");
    }

    static waiting_for = function(_tag)
    {
        if (!is_undefined(__busy) && __busy.tag == _tag) return true;
        for (var _i = 0; _i < array_length(queue); _i++) if (queue[_i].tag == _tag) return true;
        return false;
    }

    static __next = function()
    {
        if (!is_undefined(__busy) || array_length(queue) == 0) return;
        if (__socket < 0)
        {
            __socket = network_create_socket(network_socket_tcp);
            if (__socket < 0) { __fail(); return; }
            __connected = false;
            __fresh = true;
            __since = __rgb().now;
            __in = new __RgbStream();
            network_connect_raw_async(__socket, host, port);
            return;
        }
        if (!__connected) return;
        __busy = array_shift(queue);
        __since = __rgb().now;
        if (!__write(__busy.text)) __broken();
    }

    static __write = function(_text)
    {
        var _n = string_byte_length(_text);
        var _b = buffer_create(_n, buffer_fixed, 1);
        buffer_write(_b, buffer_text, _text);
        var _ok = network_send_raw(__socket, _b, _n) >= 0;
        buffer_delete(_b);
        return _ok;
    }

    static tick = function(_now)
    {
        if (__socket >= 0 && (!is_undefined(__busy) || !__connected) && _now - __since > 5000) __fail();
    }

    static close = function()
    {
        if (__socket >= 0) network_destroy(__socket);
        if (!is_undefined(__in)) __in.free();
        __in = undefined;
        __socket = -1;
        __connected = false;
        __busy = undefined;
    }

    /// Closes it for good: nothing that waits is sent
    static finish = function()
    {
        queue = [];
        close();
    }

    /// Nobody there, or no answer: every request fails
    static __fail = function()
    {
        var _all = is_undefined(__busy) ? [] : [__busy];
        for (var _i = 0; _i < array_length(queue); _i++) array_push(_all, queue[_i]);
        close();
        queue = [];
        for (var _i = 0; _i < array_length(_all); _i++) on_reply(_all[_i].tag, 0, "");
    }

    /// The server may close a connection that rests just as a request is on its way: then it is sent again, once, on a new one
    static __broken = function()
    {
        var _again = __busy;
        var _fresh = __fresh;
        if (_fresh && !is_undefined(_again)) { __fail(); return; }
        close();
        if (!is_undefined(_again)) array_insert(queue, 0, _again);
        __next();
    }

    static on_async = function()
    {
        if (__socket < 0 || (async_load[? "id"] != __socket && async_load[? "socket"] != __socket)) return;
        var _type = async_load[? "type"];
        if (_type == network_type_non_blocking_connect)
        {
            if (!async_load[? "succeeded"]) { __fail(); return; }
            __connected = true;
            __next();
        }
        else if (_type == network_type_disconnect || (_type == network_type_data && async_load[? "size"] <= 0)) __broken();
        else if (_type == network_type_data)
        {
            __in.append(async_load[? "buffer"], async_load[? "size"]);
            __read_reply();
        }
    }

    /// The position after the next line end from _at, or -1
    static __line_end = function(_at)
    {
        for (var _i = _at; _i < __in.used - 1; _i++) if (buffer_peek(__in.data, _i, buffer_u8) == 13 && buffer_peek(__in.data, _i + 1, buffer_u8) == 10) return _i + 2;
        return -1;
    }

    static __string = function(_from, _size)
    {
        if (_size <= 0) return "";
        var _b = buffer_create(_size + 1, buffer_fixed, 1);
        buffer_copy(__in.data, _from, _size, _b, 0);
        buffer_poke(_b, _size, buffer_u8, 0);
        buffer_seek(_b, buffer_seek_start, 0);
        var _t = buffer_read(_b, buffer_string);
        buffer_delete(_b);
        return _t;
    }

    static __read_reply = function()
    {
        if (is_undefined(__busy)) { __in.from = __in.used; return; }
        var _at = __in.from;
        var _status = -1, _length = 0, _chunked = false, _close = false;
        for (var _i = 0; _i < 200; _i++)
        {
            var _end = __line_end(_at);
            if (_end < 0) return; // not all here yet
            var _line = string_lower(__string(_at, _end - _at - 2));
            _at = _end;
            if (_status < 0)
            {
                var _words = string_split(_line, " ");
                if (array_length(_words) < 2 || string_pos("http/1.", _line) != 1) { __fail(); return; }
                _status = real("0" + string_digits(_words[1]));
            }
            else if (_line == "") break;
            else if (string_pos("content-length:", _line) == 1) _length = real("0" + string_digits(_line));
            else if (string_pos("transfer-encoding:", _line) == 1 && string_pos("chunked", _line) > 0) _chunked = true;
            else if (string_pos("connection:", _line) == 1 && string_pos("close", _line) > 0) _close = true;
        }
        var _body = "";
        if (_chunked)
        {
            for (var _i = 0; _i < 1000; _i++)
            {
                var _end = __line_end(_at);
                if (_end < 0) return;
                var _size = __hex(__string(_at, _end - _at - 2));
                if (_end + _size + 2 > __in.used) return;
                _body += __string(_end, _size);
                _at = _end + _size + 2;
                if (_size == 0) break;
            }
        }
        else
        {
            if (_at + _length > __in.used) return;
            _body = __string(_at, _length);
            _at += _length;
        }
        __in.from = _at;
        var _tag = __busy.tag;
        __busy = undefined;
        __fresh = false;
        if (_close) close();
        on_reply(_tag, _status, _body);
        __next();
    }

    static __hex = function(_text)
    {
        var _v = 0;
        _text = string_lower(_text);
        for (var _i = 1; _i <= string_length(_text) && _i < 8; _i++)
        {
            var _d = string_pos(string_char_at(_text, _i), "0123456789abcdef");
            if (_d == 0) break;
            _v = _v * 16 + _d - 1;
        }
        return _v;
    }
}

/// @ignore The lights of Razer's six kinds of device, as [name, row * 256 + column] for grids and [name, position] for rows
function __rgb_chroma_kinds()
{
    static _k = undefined;
    if (!is_undefined(_k)) return _k;
    var _keys = [];
    var _list = __rgb_keys().list;
    for (var _i = 0; _i < array_length(_list); _i++) if (_list[_i].razer >= 0) array_push(_keys, [_list[_i].name, _list[_i].razer, _i]);
    array_push(_keys, ["logo", 0x0014, -1]);
    var _mouse = [["Scroll wheel", 0x0203], ["Logo", 0x0703], ["Backlight", 0x0403]];
    for (var _i = 1; _i <= 7; _i++) array_push(_mouse, ["Left side " + string(_i), _i * 256]);
    for (var _i = 1; _i <= 5; _i++) array_push(_mouse, ["Bottom " + string(_i), 8 * 256 + _i]);
    for (var _i = 1; _i <= 7; _i++) array_push(_mouse, ["Right side " + string(_i), _i * 256 + 6]);
    var _row = function(_name, _n) { var _a = []; for (var _i = 0; _i < _n; _i++) array_push(_a, [_name + " " + string(_i + 1), _i]); return _a; };
    var _pad = [];
    for (var _y = 0; _y < 4; _y++) for (var _x = 0; _x < 5; _x++) array_push(_pad, ["Key " + string(_y * 5 + _x + 1), _y * 256 + _x]);
    _k = [
        { path: "keyboard", type: "keyboard", title: "Razer keyboard", effect: "CHROMA_CUSTOM_KEY", rows: 6, columns: 22, lights: _keys },
        { path: "mouse", type: "mouse", title: "Razer mouse", effect: "CHROMA_CUSTOM2", rows: 9, columns: 7, lights: _mouse },
        { path: "mousepad", type: "mousemat", title: "Razer mouse mat", effect: "CHROMA_CUSTOM", rows: 0, columns: 20, lights: _row("LED", 20) },
        { path: "headset", type: "headset", title: "Razer headset", effect: "CHROMA_CUSTOM", rows: 0, columns: 5, lights: _row("LED", 5) },
        { path: "keypad", type: "keypad", title: "Razer keypad", effect: "CHROMA_CUSTOM", rows: 4, columns: 5, lights: _pad },
        { path: "chromalink", type: "light", title: "Razer Chroma Link", effect: "CHROMA_CUSTOM", rows: 0, columns: 5, lights: _row("LED", 5) },
    ];
    return _k;
}

/// @ignore "[0,255,...]". Written by hand because json_stringify writes whole numbers as 255.0
function __rgb_chroma_numbers(_a, _from, _n)
{
    var _t = "[";
    for (var _i = 0; _i < _n; _i++) _t += ((_i > 0) ? "," : "") + string(_a[_from + _i]);
    return _t + "]";
}

/// @ignore Rows of columns, or one row when _rows is 0
function __rgb_chroma_grid(_a, _rows, _columns)
{
    if (_rows == 0) return __rgb_chroma_numbers(_a, 0, _columns);
    var _t = "[";
    for (var _y = 0; _y < _rows; _y++) _t += ((_y > 0) ? "," : "") + __rgb_chroma_numbers(_a, _y * _columns, _columns);
    return _t + "]";
}

/// @ignore The body that shows _colors on a device of this kind. A colour is 0x00BBGGRR, as in GameMaker
function __rgb_chroma_body(_kind, _colors)
{
    var _n = max(1, _kind.rows) * _kind.columns;
    var _grid = array_create(_n, 0);
    var _is_keyboard = _kind.effect == "CHROMA_CUSTOM_KEY";
    var _by_key = _is_keyboard ? array_create(_n, 0) : undefined;
    for (var _i = 0; _i < array_length(_kind.lights); _i++)
    {
        var _at = _kind.lights[_i][1];
        var _cell = (_kind.rows == 0) ? _at : (_at div 256) * _kind.columns + (_at mod 256);
        _grid[_cell] = _colors[_i];
        // "key" puts a colour on the key with that meaning, wherever the player's keyboard has it; the extra bit says "this one is set"
        if (_is_keyboard && _kind.lights[_i][2] >= 0) _by_key[_cell] = _colors[_i] + 0x01000000;
    }
    var _t = "{\"effect\":\"" + _kind.effect + "\",\"param\":";
    if (!_is_keyboard) return _t + __rgb_chroma_grid(_grid, _kind.rows, _kind.columns) + "}";
    return _t + "{\"color\":" + __rgb_chroma_grid(_grid, 6, 22) + ",\"key\":" + __rgb_chroma_grid(_by_key, 6, 22) + "}}";
}

/// @ignore
function __RgbChroma() constructor
{
    name = "chroma";
    state = "searching";

    __next_try = -1;
    __tick = 0;
    __next_beat = 0;
    __next_refresh = 0;
    __path = "";         // of the session; "" when there is none
    __session = undefined; // its connection, for the heartbeat
    __lines = {};        // path of the kind -> its connection. GameMaker hands over answers once a frame, so on a shared one six kinds would get 10 frames a second
    __opening = false;
    __frames = {};       // path of the kind -> the body that waits for the one before it
    __goodbye = undefined; // the connection that closes a session

    var _o = __rgb().opt;
    __root = new __RgbHttp(_o.chroma_host, _o.chroma_port, function(_tag, _status, _body) { __root_reply(_tag, _status, _body); });

    __devices = [];
    var _kinds = __rgb_chroma_kinds();
    for (var _i = 0; _i < array_length(_kinds); _i++)
    {
        var _kind = _kinds[_i];
        var _dev = new RgbDevice(name, _kind.type, _kind.title, array_map(_kind.lights, function(_l) { return _l[0]; }));
        _dev.vendor = "Razer";
        _dev.__owner = self;
        _dev.__kind = _kind;
        var _place = array_create(_dev.led_count, undefined);
        for (var _k = 0; _k < _dev.led_count; _k++)
        {
            var _at = _kind.lights[_k][1];
            if (_kind.type == "keyboard") _dev.__keys[_k] = _kind.lights[_k][2];
            if (_kind.rows > 0) _place[_k] = [((_at mod 256) + 0.5) / _kind.columns, ((_at div 256) + 0.5) / _kind.columns];
        }
        _dev.__lay_out(_place);
        array_push(__devices, _dev);
    }

    static tick = function(_now)
    {
        __root.tick(_now);
        if (!is_undefined(__goodbye)) __goodbye.tick(_now);
        if (state == "searching" && (__next_try < 0 || _now >= __next_try))
        {
            __next_try = _now + __rgb().opt.retry_seconds * 1000;
            if (!__root.waiting_for("version")) __root.request("version", "GET", "/razer/chromasdk");
        }
        if (state != "ready") return;
        var _held = __anything_wanted();
        if (__path == "")
        {
            if (_held && !__opening && _now >= __next_try) __open();
            return;
        }
        __session.tick(_now);
        for (var _i = 0; _i < array_length(__devices) && __path != ""; _i++)
        {
            var _line = __lines[$ __devices[_i].__kind.path];
            if (!is_undefined(_line)) _line.tick(_now);
        }
        if (__path == "") return; // it just went
        if (!_held) { __close_session(); return; }
        if (_now >= __next_beat && !__session.waiting_for("heartbeat"))
        {
            __next_beat = _now + 1000;
            __tick++;
            __session.request("heartbeat", "PUT", __path + "/heartbeat", "{\"tick\":" + string(__tick) + "}");
        }
        // Razer's service ignores the first frames of a session, and forgets them when another program takes a turn
        if (_now >= __next_refresh)
        {
            __next_refresh = _now + 1000;
            for (var _i = 0; _i < array_length(__devices); _i++) if (__devices[_i].active) __devices[_i].__sent = undefined;
        }
    }

    static __anything_wanted = function()
    {
        for (var _i = 0; _i < array_length(__devices); _i++) if (__devices[_i].__want) return true;
        return false;
    }

    static on_async = function()
    {
        __root.on_async();
        if (!is_undefined(__session)) __session.on_async();
        for (var _i = 0; _i < array_length(__devices); _i++)
        {
            var _line = __lines[$ __devices[_i].__kind.path];
            if (!is_undefined(_line)) _line.on_async();
        }
        if (!is_undefined(__goodbye)) __goodbye.on_async();
    }

    static __open = function()
    {
        var _o = __rgb().opt;
        var _text = function(_t, _max) { return json_stringify(string_copy(_t, 1, _max)); };
        __opening = true;
        __root.request("open", "POST", "/razer/chromasdk", "{\"title\":" + _text(_o.name, 64) + ",\"description\":" + _text(_o.description, 256)
            + ",\"author\":{\"name\":" + _text(_o.author, 64) + ",\"contact\":" + _text(_o.contact, 64)
            + "},\"device_supported\":[\"keyboard\",\"mouse\",\"headset\",\"mousepad\",\"keypad\",\"chromalink\"],\"category\":\"game\"}");
    }

    static __root_reply = function(_tag, _status, _body)
    {
        var _s = __rgb();
        var _r = undefined;
        try { _r = json_parse(_body); } catch (_e) { _r = undefined; }
        if (_tag == "version")
        {
            if (state != "searching" || _status != 200 || !is_struct(_r)) return;
            state = "ready";
            __next_try = _s.now;
            for (var _i = 0; _i < array_length(__devices); _i++) array_push(_s.devices, __devices[_i]);
            __rgb_event(RgbEvent.BackendReady, name, "Razer Chroma " + string(_r[$ "version"] ?? ""));
            __rgb_event(RgbEvent.DevicesChanged, name, string(array_length(__devices)) + " kinds of device");
            return;
        }
        __opening = false;
        if (_status == 0) { __lost("no answer"); return; }
        var _uri = is_struct(_r) ? (_r[$ "uri"] ?? "") : "";
        // http://localhost:54236/chromasdk
        var _p = string_pos("://", _uri);
        var _rest = string_delete(_uri, 1, _p + 2);
        var _slash = string_pos("/", _rest);
        var _where = (_slash > 0) ? string_split(string_copy(_rest, 1, _slash - 1), ":") : [];
        if (_p == 0 || array_length(_where) != 2 || string_digits(_where[1]) == "")
        {
            __next_try = _s.now + _s.opt.retry_seconds * 1000;
            __rgb_error(name, "it opened no session: " + string_copy(_body, 1, 200));
            return;
        }
        __path = string_delete(_rest, 1, _slash - 1);
        // The same computer as before: the answer says localhost, which may mean an address the service doesn't listen on
        __session = new __RgbHttp(_s.opt.chroma_host, real(_where[1]), function(_tag, _status, _body) { __session_reply(_tag, _status, _body); });
        __next_beat = _s.now + 1000;
        __next_refresh = _s.now + 1000;
        __frames = {};
        __leave_with_guard();
        for (var _i = 0; _i < array_length(__devices); _i++) if (__devices[_i].__want) { __devices[_i].active = true; __devices[_i].__sent = undefined; }
    }

    static __session_reply = function(_tag, _status, _body)
    {
        if (__path == "") return;
        if (_status == 0 || _status == 404) { __session_gone(); return; }
        var _waits = __frames[$ _tag];
        if (is_undefined(_waits)) return;
        struct_remove(__frames, _tag);
        __lines[$ _tag].request(_tag, "PUT", __path + "/" + _tag, _waits);
    }

    /// Sends a body to a kind of device. One at a time for each: while it waits for the answer only the newest is kept
    static __put = function(_path, _body)
    {
        var _line = __lines[$ _path];
        if (is_undefined(_line))
        {
            _line = new __RgbHttp(__session.host, __session.port, function(_tag, _status, _reply) { __session_reply(_tag, _status, _reply); });
            __lines[$ _path] = _line;
        }
        if (_line.waiting_for(_path)) __frames[$ _path] = _body;
        else _line.request(_path, "PUT", __path + "/" + _path, _body);
    }

    static take = function(_dev)
    {
        if (__path == "") return; // tick opens the session
        _dev.active = true;
    }

    static give_back = function(_dev)
    {
        if (!_dev.active) return;
        _dev.active = false;
        // The last one closes the session, in tick
        if (__path != "" && __anything_wanted()) __put(_dev.__kind.path, "{\"effect\":\"CHROMA_NONE\"}");
    }

    static show = function(_dev)
    {
        if (__path == "") return false;
        __put(_dev.__kind.path, __rgb_chroma_body(_dev.__kind, _dev.__out));
        return __path != "";
    }

    static __leave_with_guard = function()
    {
        var _b = buffer_create(256, buffer_grow, 1);
        if (__path != "") buffer_write(_b, buffer_text, __session.__text("DELETE", __path, undefined, true));
        __rgb_guard_set(1, __rgb().opt.chroma_host, (__path != "") ? __session.port : 0, _b, buffer_tell(_b));
        buffer_delete(_b);
    }

    static __forget_session = function()
    {
        if (!is_undefined(__session)) __session.finish();
        __session = undefined;
        var _open = struct_get_names(__lines);
        for (var _i = 0; _i < array_length(_open); _i++) __lines[$ _open[_i]].finish();
        __lines = {};
        __path = "";
        __frames = {};
        for (var _i = 0; _i < array_length(__devices); _i++) { __devices[_i].active = false; __devices[_i].__sent = undefined; }
    }

    /// The service ended the session: open another one if it is still there
    static __session_gone = function()
    {
        __forget_session();
        __leave_with_guard();
        __next_try = __rgb().now + 1000;
    }

    static __close_session = function()
    {
        // On a connection of its own: the session's may be waiting for an answer
        if (!is_undefined(__goodbye)) __goodbye.finish();
        __goodbye = new __RgbHttp(__session.host, __session.port, function(_tag, _status, _body) { __goodbye.finish(); });
        __goodbye.request("close", "DELETE", __path);
        __forget_session();
        __leave_with_guard();
    }

    static __lost = function(_why)
    {
        __forget_session();
        __leave_with_guard();
        state = "searching";
        __next_try = __rgb().now + __rgb().opt.retry_seconds * 1000;
        var _s = __rgb();
        _s.devices = array_filter(_s.devices, function(_d) { return _d.backend != "chroma"; });
        for (var _i = 0; _i < array_length(__devices); _i++) __devices[_i].__want = false;
        __rgb_event(RgbEvent.BackendLost, name, _why);
        __rgb_event(RgbEvent.DevicesChanged, name, "0 devices");
    }

    static stop = function()
    {
        state = "off";
        __root.finish();
        if (!is_undefined(__goodbye)) __goodbye.finish();
        if (__path == "") return;
        // The guard closes the session: it can wait for the answer, the game can't
        if (!__rgb().guard)
        {
            var _t = __session.__text("DELETE", __path, undefined, true);
            var _b = buffer_create(string_byte_length(_t), buffer_fixed, 1);
            buffer_write(_b, buffer_text, _t);
            var _s = network_create_socket(network_socket_tcp);
            if (_s >= 0)
            {
                if (network_connect_raw(_s, __session.host, __session.port) >= 0) network_send_raw(_s, _b, buffer_get_size(_b));
                __rgb_close_later(_s);
            }
            buffer_delete(_b);
        }
        __session.finish();
        __path = "";
    }
}
