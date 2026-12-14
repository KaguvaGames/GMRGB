// Fake lighting programs for the autotest, inside the game itself: an OpenRGB SDK server and a Razer Chroma REST service. They
// listen on 127.0.0.1, keep every byte they get and touch no device. What they answer comes from scr_rgb_golden.

/// Bytes of a buffer in hexadecimal
function fake_hex(_b, _from, _n)
{
    static _d = "0123456789abcdef";
    var _t = buffer_create(_n * 2 + 1, buffer_fixed, 1);
    for (var _i = 0; _i < _n; _i++)
    {
        var _v = buffer_peek(_b, _from + _i, buffer_u8);
        buffer_write(_t, buffer_u8, string_byte_at(_d, (_v div 16) + 1));
        buffer_write(_t, buffer_u8, string_byte_at(_d, (_v mod 16) + 1));
    }
    buffer_write(_t, buffer_u8, 0);
    buffer_seek(_t, buffer_seek_start, 0);
    var _s = buffer_read(_t, buffer_string);
    buffer_delete(_t);
    return _s;
}

/// A new buffer with the bytes of a text in hexadecimal
function fake_unhex(_hex)
{
    var _value = function(_c) { return (_c >= 97) ? _c - 87 : _c - 48; };
    var _n = string_length(_hex) div 2;
    var _t = buffer_create(_n * 2 + 1, buffer_fixed, 1);
    buffer_write(_t, buffer_string, _hex);
    var _b = buffer_create(max(1, _n), buffer_fixed, 1);
    for (var _i = 0; _i < _n; _i++) buffer_poke(_b, _i, buffer_u8, _value(buffer_peek(_t, _i * 2, buffer_u8)) * 16 + _value(buffer_peek(_t, _i * 2 + 1, buffer_u8)));
    buffer_delete(_t);
    return _b;
}

/// A TCP server that keeps what arrives on each connection. on_data(socket, stream) understands it
function FakeServer(_port, _on_data) constructor
{
    port = _port;
    on_data = _on_data;
    server = network_create_server_raw(network_socket_tcp, _port, 16);
    sockets = {};   // string(socket) -> __RgbStream
    connects = 0;
    disconnects = 0;

    static on_async = function()
    {
        if (server < 0) return;
        var _type = async_load[? "type"];
        if (_type == network_type_connect && async_load[? "id"] == server)
        {
            sockets[$ string(async_load[? "socket"])] = new __RgbStream();
            connects++;
        }
        else if (_type == network_type_disconnect && async_load[? "id"] == server)
        {
            var _k = string(async_load[? "socket"]);
            if (!struct_exists(sockets, _k)) return;
            sockets[$ _k].free();
            struct_remove(sockets, _k);
            disconnects++;
        }
        else if (_type == network_type_data && struct_exists(sockets, string(async_load[? "id"])))
        {
            var _s = async_load[? "id"], _stream = sockets[$ string(_s)];
            _stream.append(async_load[? "buffer"], async_load[? "size"]);
            on_data(_s, _stream);
        }
    }

    /// Closes the connections, as a program that ends
    static drop = function()
    {
        var _k = struct_get_names(sockets);
        for (var _i = 0; _i < array_length(_k); _i++)
        {
            network_destroy(real(_k[_i]));
            sockets[$ _k[_i]].free();
        }
        sockets = {};
    }

    static destroy = function()
    {
        drop();
        if (server >= 0) network_destroy(server);
        server = -1;
    }
}

/// An OpenRGB SDK server that speaks one version of the protocol (0 to 6)
function FakeOpenRgb(_port, _protocol) constructor
{
    protocol = _protocol;
    golden = rgb_golden_openrgb()[_protocol];
    log = "";           // everything received, in hexadecimal
    packets = [];       // { device, packet, hex }
    frames = 0;         // UPDATELEDS packets
    pings = 0;          // times it was asked only whether it is still there: every 5 seconds, so not in the log
    __ask = true;       // whether the next question is about the devices: at first, and after tell_changed
    errors = [];
    silent = false;     // true: it listens and says nothing
    devices = [];       // { b, size, mode_at, colors_at, count }: what it answers for each device, which the game changes
    for (var _i = 0; _i < array_length(golden.devices); _i++)
    {
        var _d = golden.devices[_i];
        array_push(devices, { b: fake_unhex(_d.hex), size: string_length(_d.hex) div 2, mode_at: _d.mode_at, colors_at: _d.colors_at, count: _d.count });
    }
    net = new FakeServer(_port, function(_socket, _stream) { __read(_socket, _stream); });

    static clear = function() { log = ""; packets = []; frames = 0; }

    static send = function(_socket, _device, _packet, _b, _size)
    {
        var _p = buffer_create(16 + _size, buffer_fixed, 1);
        buffer_write(_p, buffer_text, "ORGB");
        buffer_write(_p, buffer_u32, _device);
        buffer_write(_p, buffer_u32, _packet);
        buffer_write(_p, buffer_u32, _size);
        if (_size > 0) buffer_copy(_b, 0, _size, _p, 16);
        // In two pieces, so that the library has to put packets together
        var _cut = min(16 + _size, 11);
        network_send_raw(_socket, _p, _cut);
        if (16 + _size > _cut)
        {
            var _rest = buffer_create(16 + _size - _cut, buffer_fixed, 1);
            buffer_copy(_p, _cut, 16 + _size - _cut, _rest, 0);
            network_send_raw(_socket, _rest, 16 + _size - _cut);
            buffer_delete(_rest);
        }
        buffer_delete(_p);
    }

    static send_hex = function(_socket, _device, _packet, _hex)
    {
        var _b = fake_unhex(_hex);
        send(_socket, _device, _packet, _b, string_length(_hex) div 2);
        buffer_delete(_b);
    }

    /// Tells every client that the devices changed
    static tell_changed = function()
    {
        __ask = true;
        var _k = struct_get_names(net.sockets);
        for (var _i = 0; _i < array_length(_k); _i++) send(real(_k[_i]), 0, 100, -1, 0);
    }

    static mode = function(_i) { return buffer_peek(devices[_i].b, devices[_i].mode_at, buffer_s32); }
    static color = function(_i, _led) { return buffer_peek(devices[_i].b, devices[_i].colors_at + 4 * _led, buffer_u32); }

    /// Whether a device is as it was before the game came
    static as_before = function(_i) { return fake_hex(devices[_i].b, 0, devices[_i].size) == golden.devices[_i].hex; }

    static __read = function(_socket, _stream)
    {
        for (var _limit = 0; _limit < 1000; _limit++)
        {
            var _at = _stream.from, _b = _stream.data;
            if (_stream.used - _at < 16) return;
            var _size = buffer_peek(_b, _at + 12, buffer_u32);
            if (_stream.used - _at < 16 + _size) return;
            _stream.from += 16 + _size;
            var _hex = fake_hex(_b, _at, 16 + _size);
            var _device = buffer_peek(_b, _at + 4, buffer_u32), _packet = buffer_peek(_b, _at + 8, buffer_u32);
            if (_packet == 0 && !__ask) pings++; else log += _hex;
            if (_packet == 0) __ask = false;
            array_push(packets, { device: _device, packet: _packet, hex: _hex });
            if (string_copy(_hex, 1, 8) != "4f524742") array_push(errors, "no magic");
            if (silent) continue;
            var _i = array_get_index(golden.ids, _device);
            switch (_packet)
            {
                case 40: if (protocol > 0) send_hex(_socket, 0, 40, __u32(protocol)); break;
                case 50: break;
                case 0: send_hex(_socket, 0, 0, golden.count); break;
                case 1:
                    if (_i >= 0) send(_socket, _device, 1, devices[_i].b, devices[_i].size);
                    else array_push(errors, "data of device " + string(_device));
                    break;
                case 1050:
                    frames++;
                    if (_i < 0 || _size != 6 + 4 * devices[_i].count || buffer_peek(_b, _at + 16, buffer_u32) != _size || buffer_peek(_b, _at + 20, buffer_u16) != devices[_i].count)
                    {
                        array_push(errors, "UPDATELEDS: " + _hex);
                        break;
                    }
                    buffer_copy(_b, _at + 22, 4 * devices[_i].count, devices[_i].b, devices[_i].colors_at);
                    break;
                case 1101:
                    if (_i < 0 || buffer_peek(_b, _at + 16, buffer_u32) != _size) { array_push(errors, "UPDATEMODE: " + _hex); break; }
                    // As the real one: the mode must be one that the device has, with the same data
                    if (string_pos(string_delete(_hex, 1, 48), golden.devices[_i].hex) == 0) { array_push(errors, "another mode: " + _hex); break; }
                    buffer_poke(devices[_i].b, devices[_i].mode_at, buffer_s32, buffer_peek(_b, _at + 20, buffer_s32));
                    break;
                default: array_push(errors, "packet " + string(_packet));
            }
        }
    }

    static __u32 = function(_v)
    {
        var _b = buffer_create(4, buffer_fixed, 1);
        buffer_write(_b, buffer_u32, _v);
        var _h = fake_hex(_b, 0, 4);
        buffer_delete(_b);
        return _h;
    }

    static destroy = function()
    {
        net.destroy();
        for (var _i = 0; _i < array_length(devices); _i++) buffer_delete(devices[_i].b);
        devices = [];
    }
}

/// Razer's Chroma REST service: the fixed port, and the one that each session gets
function FakeChroma(_port) constructor
{
    port = _port;
    requests = [];      // { where, line, head, body, at }: where is "root" or "session"
    errors = [];
    open = false;       // whether there is a session
    sessions = 0;
    closed_at = -1;
    shown = {};         // path -> last body
    frames = 0;
    most_waiting = 0;   // requests of one device that came before the answer to the one before
    chunked = false;    // how it writes its answers
    hold = false;       // true: it keeps the answers to itself until release()
    held = [];
    mute = false;       // true: it hears and says nothing
    sid = "";           // newer versions put the session in the path: "/sid=7"
    root = new FakeServer(_port, function(_socket, _stream) { __read("root", _socket, _stream); });
    session = new FakeServer(_port + 1, function(_socket, _stream) { __read("session", _socket, _stream); });

    static on_async = function() { root.on_async(); session.on_async(); }
    static destroy = function() { root.destroy(); session.destroy(); }
    static clear = function() { requests = []; frames = 0; }

    static count = function(_line)
    {
        var _n = 0;
        for (var _i = 0; _i < array_length(requests); _i++) if (requests[_i].line == _line) _n++;
        return _n;
    }

    static last = function(_line)
    {
        for (var _i = array_length(requests) - 1; _i >= 0; _i--) if (requests[_i].line == _line) return requests[_i];
        return undefined;
    }

    static __read = function(_where, _socket, _stream)
    {
        for (var _limit = 0; _limit < 100; _limit++)
        {
            var _n = _stream.used - _stream.from;
            if (_n <= 0) return;
            var _b = buffer_create(_n + 1, buffer_fixed, 1);
            buffer_copy(_stream.data, _stream.from, _n, _b, 0);
            buffer_poke(_b, _n, buffer_u8, 0);
            buffer_seek(_b, buffer_seek_start, 0);
            var _t = buffer_read(_b, buffer_string);
            buffer_delete(_b);
            var _end = string_pos("\r\n\r\n", _t);
            if (_end == 0) return;
            var _head = string_copy(_t, 1, _end - 1);
            var _lines = string_split(_head, "\r\n");
            var _length = 0;
            for (var _i = 1; _i < array_length(_lines); _i++) if (string_pos("Content-Length: ", _lines[_i]) == 1) _length = real(string_delete(_lines[_i], 1, 16));
            var _head_bytes = string_byte_length(_head) + 4;
            if (_n < _head_bytes + _length) return;
            _stream.from += _head_bytes + _length;
            __answer(_where, _socket, { where: _where, line: string_replace(_lines[0], " HTTP/1.1", ""), head: _head, body: string_delete(_t, 1, _end + 3), at: current_time });
        }
    }

    static __answer = function(_where, _socket, _r)
    {
        array_push(requests, _r);
        if (mute) { open = false; return; }
        if (string_pos("\r\nHost: localhost:" + string((_where == "root") ? port : port + 1), _r.head) == 0) array_push(errors, "Host: " + _r.head);
        if (string_pos(" HTTP/1.1\r\n", _r.head) == 0) array_push(errors, "version: " + _r.head);
        var _path = "/chromasdk" + sid;
        if (_where == "root")
        {
            if (_r.line == "GET /razer/chromasdk") __reply(_socket, "200 OK", "{\"core\":\"3.36.1\",\"device\":\"3.36.1\",\"version\":\"3.36.1\"}");
            else if (_r.line == "POST /razer/chromasdk")
            {
                open = true;
                sessions++;
                shown = {};
                __reply(_socket, "200 OK", "{\"sessionid\":" + string(port + 1) + ",\"uri\":\"http://localhost:" + string(port + 1) + _path + "\"}");
            }
            else { array_push(errors, _r.line); __reply(_socket, "404 Not Found", ""); }
            return;
        }
        if (!open) { __reply(_socket, "404 Not Found", ""); return; }
        if (_r.line == "DELETE " + _path)
        {
            open = false;
            closed_at = current_time;
            __reply(_socket, "200 OK", "{\"result\":0}");
            return;
        }
        if (_r.line == "PUT " + _path + "/heartbeat")
        {
            __reply(_socket, "200 OK", "{\"tick\":1}", _r.line);
            return;
        }
        var _kinds = ["keyboard", "mouse", "mousepad", "headset", "keypad", "chromalink"];
        for (var _i = 0; _i < 6; _i++)
        {
            if (_r.line != "PUT " + _path + "/" + _kinds[_i]) continue;
            frames++;
            shown[$ _kinds[_i]] = _r.body;
            __reply(_socket, "200 OK", "{\"result\":0}", _r.line);
            return;
        }
        array_push(errors, _r.line);
        __reply(_socket, "404 Not Found", "");
    }

    static __reply = function(_socket, _status, _body, _line = "")
    {
        var _t = "HTTP/1.1 " + _status + "\r\nContent-Type: application/json\r\nServer: Microsoft-HTTPAPI/2.0\r\n";
        if (chunked && _body != "")
        {
            var _cut = string_length(_body) div 2;
            _t += "Transfer-Encoding: chunked\r\n\r\n" + __hex(_cut) + "\r\n" + string_copy(_body, 1, _cut) + "\r\n" + __hex(string_length(_body) - _cut) + "\r\n" + string_delete(_body, 1, _cut) + "\r\n0\r\n\r\n";
        }
        else _t += "Content-Length: " + string(string_byte_length(_body)) + "\r\n\r\n" + _body;
        if (hold)
        {
            array_push(held, [_socket, _t, _line]);
            var _same = 0;
            for (var _i = 0; _i < array_length(held); _i++) if (held[_i][2] == _line) _same++;
            most_waiting = max(most_waiting, _same);
        }
        else __write(_socket, _t);
    }

    static release = function()
    {
        hold = false;
        for (var _i = 0; _i < array_length(held); _i++) __write(held[_i][0], held[_i][1]);
        held = [];
    }

    static __hex = function(_v)
    {
        static _d = "0123456789abcdef";
        return ((_v >= 16) ? string_char_at(_d, (_v div 16) + 1) : "") + string_char_at(_d, (_v mod 16) + 1);
    }

    static __write = function(_socket, _t)
    {
        var _n = string_byte_length(_t);
        var _b = buffer_create(_n, buffer_fixed, 1);
        buffer_write(_b, buffer_text, _t);
        network_send_raw(_socket, _b, _n);
        buffer_delete(_b);
    }
}
