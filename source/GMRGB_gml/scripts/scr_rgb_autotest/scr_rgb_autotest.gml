// GMRGB unattended autotest: GMRGB_AUTOTEST=1 or the argument -rgb_autotest. It never reaches a real lighting program: every
// connection goes to the fake servers of scr_rgb_fakes, on ports that no real one uses.
//
//   keys, layers, effects: the colours, worked out at chosen moments
//   OpenRGB, for versions 0 to 6 of the protocol: every byte both ways, against scr_rgb_golden
//   Chroma: every request, against scr_rgb_golden, and the life of a session
//   Logitech (Windows): the calls, with a DLL of our own (GMRGB_FAKE_LOGITECH=its full path; tests/native/fake_logitech.cpp)
//   failures: nobody there, a server that says nothing, says nonsense, dies and comes back
// Then it takes pictures of the demo and quits.
//
// GMRGB_CRASH=<port> is another thing: the game lights an OpenRGB server on that port (tests/native/fake_openrgb) and waits to be
// killed; with GMRGB_CRASH_QUIT=1 it ends by itself instead, in the usual way.
// Output: gmrgb_autotest_log.txt in the save folder ("done pass=N fail=M" last) + gmrgb_autotest_*.png

// A new port for every fake server: macOS and Linux keep one that was just closed for a minute
#macro AT_ORGB (16742 + 2 * global.at.index)
#macro AT_CHROMA (15423 + 2 * global.at.index)

function at_log(_line)
{
    show_debug_message("[GMRGB autotest] " + _line);
    var _f = file_text_open_append("gmrgb_autotest_log.txt");
    file_text_write_string(_f, _line);
    file_text_writeln(_f);
    file_text_close(_f);
}

function at_check(_name, _ok, _detail = "")
{
    if (_ok) global.at.pass++; else global.at.fail++;
    at_log((_ok ? "PASS " : "FAIL ") + global.at.suite + ": " + _name + ((_ok || _detail == "") ? "" : "  (" + string(_detail) + ")"));
}

function at_equal(_name, _got, _want)
{
    var _g = string(_got), _w = string(_want);
    var _detail = "";
    if (_g != _w)
    {
        var _i = 1;
        while (_i <= string_length(_g) && _i <= string_length(_w) && string_char_at(_g, _i) == string_char_at(_w, _i)) _i++;
        var _from = max(1, _i - 30);
        _detail = "from character " + string(_i) + ": got ..." + string_copy(_g, _from, 160) + "..., expected ..." + string_copy(_w, _from, 160) + "...";
    }
    at_check(_name, _g == _w, _detail);
}

/// One step: run() once, then wait until till() is true (a FAIL after _ms)
function at_step(_name, _run, _till = undefined, _ms = 4000) { return { name: _name, run: _run, till: _till, ms: _ms }; }

/// Let time pass, then check
function at_after(_name, _run, _ms, _check) { return { name: _name, run: _run, till: undefined, ms: _ms, check: _check }; }

function rgb_autotest_begin()
{
    if (file_exists("gmrgb_autotest_log.txt")) file_delete("gmrgb_autotest_log.txt");
    exception_unhandled_handler(function(_x)
    {
        at_log("FAIL unhandled exception: " + string(_x.longMessage));
        at_log("done pass=" + string(global.at.pass) + " fail=" + string(global.at.fail + 1));
        return 1;
    });
    global.at = { pass: 0, fail: 0, suite: "", suites: [], index: -1, steps: [], step: -1, c: undefined, started: 0, waiting: false, net: [], frames: 0,
        shot: -1, shot_at: 0, t0: current_time, events: [], errors: [] };
    var _os = (os_type == os_windows) ? "windows" : ((os_type == os_macosx) ? "macos" : ((os_type == os_linux) ? "linux" : string(os_type)));
    at_log("GMRGB " + RGB_VERSION + " autotest on " + _os + ", native part " + (__rgb_has_native() ? rgb_native_version() : "missing"));
    var _s = global.at.suites;
    array_push(_s, at_suite_keys(), at_suite_layers(), at_suite_effects());
    for (var _p = 0; _p <= 6; _p++) array_push(_s, at_suite_openrgb(_p));
    array_push(_s, at_suite_openrgb_life(), at_suite_openrgb_failures(), at_suite_chroma("", false), at_suite_chroma("/sid=7", true), at_suite_chroma_failures());
    if (environment_get_variable("GMRGB_FAKE_LOGITECH") != "") array_push(_s, at_suite_logitech());
    else at_log("SKIP Logitech with a DLL: GMRGB_FAKE_LOGITECH is not set");
    array_push(_s, at_suite_no_logitech(), at_suite_end());
}

/// From the Async - Networking event: the fake servers of the suite that is running
function rgb_autotest_async()
{
    var _n = global.at.net;
    for (var _i = 0; _i < array_length(_n); _i++) _n[_i].on_async();
}

function rgb_autotest_step()
{
    var _a = global.at;
    _a.frames++;
    if (_a.index < array_length(_a.suites))
    {
        if (!_a.waiting && _a.step + 1 >= array_length(_a.steps))
        {
            _a.index++;
            if (_a.index >= array_length(_a.suites)) return;
            _a.suite = _a.suites[_a.index].name;
            _a.steps = _a.suites[_a.index].steps;
            _a.c = _a.suites[_a.index].c;
            _a.step = -1;
            at_log("-- " + _a.suite);
        }
        if (!_a.waiting)
        {
            _a.step++;
            _a.started = current_time;
            _a.frames = 0;
            _a.waiting = true;
            var _st = _a.steps[_a.step];
            if (!is_undefined(_st.run)) method(_a.c, _st.run)();
            if (is_undefined(_st.till) && !struct_exists(_st, "check")) _a.waiting = false;
            return;
        }
        var _s = _a.steps[_a.step], _late = current_time - _a.started >= _s.ms && _a.frames >= _s.ms / 40; // a slow computer gets more time
        if (struct_exists(_s, "check"))
        {
            if (!_late) return;
            at_check(_s.name, method(_a.c, _s.check)());
            _a.waiting = false;
            return;
        }
        var _ok = method(_a.c, _s.till)();
        if (!_ok && !_late) return;
        at_check(_s.name, _ok, "not after " + string(_s.ms) + " ms; last error: " + rgb_last_error());
        _a.waiting = false;
        return;
    }
    at_pictures();
}

/// The demo, as a player would see it
function at_pictures()
{
    var _a = global.at, _d = global.rd;
    if (current_time < _a.shot_at) return;
    _a.suite = "demo";
    var _names = ["game", "cooldowns", "hit", "menu"];
    if (_a.shot >= 0)
    {
        screen_save("gmrgb_autotest_" + _names[_a.shot] + ".png");
        at_check("picture of " + _names[_a.shot], true);
    }
    _a.shot++;
    _a.shot_at = current_time + 1200;
    switch (_a.shot)
    {
        case 0: rgb_stop(); rd_start(false); _d.health = 0.75; break;
        case 1: rd_ability("q", 2500); rd_ability("e", 1500); rd_ability("r", 8000); break;
        case 2:
            at_equal("a cooldown is on its key", rgb_device_key_color(_d.keyboard, "r") != rgb_device_key_color(_d.keyboard, "f"), true);
            rd_hit(0.3);
            _a.shot_at = current_time + 120;
            break;
        case 3: rd_menu(true); break;
        case 4:
            rd_menu(false);
            at_log("done pass=" + string(_a.pass) + " fail=" + string(_a.fail) + " seconds=" + string((current_time - _a.t0) / 1000));
            _a.shot_at = current_time + 1000000000;
            game_end();
    }
}

#region Keys, layers and effects

function at_suite_keys()
{
    return { name: "keys", c: {}, steps: [at_step("", function()
    {
        at_equal("a name", rgb_key_name("w"), "w");
        at_equal("capitals and spaces", rgb_key_name("Left Shift"), "left_shift");
        at_equal("a character", rgb_key_name("["), "left_bracket");
        at_equal("another name", rgb_key_name("esc"), "escape");
        at_equal("ord()", rgb_key_name(ord("W")), "w");
        at_equal("ord() of a number", rgb_key_name(ord("1")), "1");
        at_equal("vk_ codes", string_join(",", rgb_key_name(vk_escape), rgb_key_name(vk_space), rgb_key_name(vk_enter), rgb_key_name(vk_up), rgb_key_name(vk_f5), rgb_key_name(vk_numpad3),
            rgb_key_name(vk_shift), rgb_key_name(vk_rcontrol), rgb_key_name(vk_backspace), rgb_key_name(vk_add), rgb_key_name(vk_pagedown), rgb_key_name(vk_lalt)),
            "escape,space,enter,up,f5,numpad_3,left_shift,right_control,backspace,numpad_plus,page_down,left_alt");
        at_check("no such key", !rgb_key_exists("ñandú") && !rgb_key_exists(7) && !rgb_key_exists(-1) && !rgb_key_exists(999) && rgb_key_name("nope") == "");
        at_check("every group's keys exist", array_length(__rgb_key_indexes(rgb_key_groups())) == 10 + 12 + 4 + 4 + 26 + 17 + 8);
        var _names = rgb_key_names(), _ok = true, _own = {}, _rz = {}, _lg = {};
        for (var _i = 0; _i < array_length(_names); _i++)
        {
            var _k = __rgb_keys().list[_i];
            if (rgb_key_name(_names[_i]) != _names[_i] || struct_exists(_own, _names[_i])) _ok = false;
            if (_k.razer >= 0 && struct_exists(_rz, string(_k.razer))) _ok = false;
            if (_k.logitech >= 0 && struct_exists(_lg, string(_k.logitech))) _ok = false;
            if (_k.vk >= 0 && __rgb_keys().vk[_k.vk] != _i) _ok = false;
            _own[$ _names[_i]] = 1; _rz[$ string(_k.razer)] = 1; _lg[$ string(_k.logitech)] = 1;
        }
        at_check("no name or number is used twice", _ok);
        rgb_key_group_set("abilities", ["q", ord("E")]);
        at_equal("a group of our own", array_length(__rgb_key_indexes(["abilities", "wasd", ["x"]])), 7);
        at_equal("an unknown key is reported", (array_length(__rgb_key_indexes("foo")) == 0) ? rgb_last_error() : "", "unknown key: foo");
        at_equal("the key under the mouse", rgb_draw_keyboard_key_at(100, 50, 2250, 100 + 250 + 5, 50 + 225 + 5), "w");
        at_equal("no key under the mouse", rgb_draw_keyboard_key_at(100, 50, 2250, 100 + 130, 50 + 50), "");
    })] };
}

function at_suite_layers()
{
    return { name: "layers", c: {}, steps: [at_step("", function()
    {
        rgb_stop();
        rgb_layer_clear();
        var _hide = [global.rd.ground, global.rd.abilities, global.rd.alerts, global.rd.cover];
        for (var _i = 0; _i < 4; _i++) _hide[_i].visible = _i == 0;
        var _k = rgb_virtual_add("keyboard"), _s = rgb_virtual_add("ledstrip", 4);
        _s.zones = [{ name: "A", first: 0, count: 2 }, { name: "B", first: 2, count: 2 }];
        var _c = function(_d, _key) { __rgb_compose(_d, 0); return rgb_device_key_color(_d, _key); };
        var _l = function(_d) { __rgb_compose(_d, 0); return variable_clone(_d.__out); };
        at_check("nothing painted: not wanted", !__rgb_compose(_k, 0));
        rgb_set_key("w", c_red);
        at_check("painted: wanted", __rgb_compose(_k, 0));
        at_check("a device without that key isn't", !__rgb_compose(_s, 0));
        at_equal("a key", _c(_k, "w"), c_red);
        at_equal("the others are dark", _c(_k, "a"), c_black);
        rgb_set_all(c_navy);
        at_equal("a key wins over everything, even painted before", _c(_k, "w"), c_red);
        rgb_set_type("ledstrip", c_green);
        at_equal("a type over everything", _l(_s), [c_green, c_green, c_green, c_green]);
        rgb_set_device(_s, c_yellow);
        rgb_set_zone(_s, "B", c_white);
        rgb_set_led(_s, 3, c_lime);
        at_equal("device, zone, light", _l(_s), [c_yellow, c_yellow, c_white, c_lime]);
        rgb_set_led(_s, "LED 1", c_aqua);
        rgb_set_zone(_s, 1, c_blue);
        at_equal("by name and by number", _l(_s), [c_aqua, c_yellow, c_blue, c_lime]);
        at_check("what isn't there", !rgb_set_led(_s, 4, 0) && !rgb_set_led(_s, "?", 0) && !rgb_set_zone(_s, 2, 0) && !rgb_set_zone(_s, "C", 0));
        rgb_clear_keys("w");
        at_equal("clear a key", _c(_k, "w"), c_navy);

        var _top = rgb_layer_create(5), _mid = rgb_layer_create(5), _low = rgb_layer_create(-1);
        rgb_set_key("a", c_red, 1, _top);
        rgb_set_key("a", c_lime, 1, _mid);
        rgb_set_key("a", c_white, 1, _low);
        at_equal("of two equal layers the newer is on top", _c(_k, "a"), c_lime);
        rgb_layer_set_priority(_top, 6);
        at_equal("the higher priority is on top", _c(_k, "a"), c_red);
        _top.visible = false;
        at_equal("hidden", _c(_k, "a"), c_lime);
        _top.visible = true;
        rgb_set_key("a", make_color_rgb(200, 100, 0), 0.5, _top);
        _mid.visible = false;
        rgb_set_all(make_color_rgb(100, 0, 50));
        at_equal("alpha", _c(_k, "a"), merge_color(make_color_rgb(100, 0, 50), make_color_rgb(200, 100, 0), 0.5));
        rgb_set_key("a", make_color_rgb(200, 100, 0), 1, _top);
        _top.opacity = 0.5;
        at_equal("a layer's opacity", _c(_k, "a"), merge_color(make_color_rgb(100, 0, 50), make_color_rgb(200, 100, 0), 0.5));
        _top.opacity = 1;
        _top.blend = RgbBlend.Add;
        at_equal("add", _c(_k, "a"), make_color_rgb(255, 100, 50));
        _top.blend = RgbBlend.Max;
        at_equal("max", _c(_k, "a"), make_color_rgb(200, 100, 50));
        _top.blend = RgbBlend.Multiply;
        at_equal("multiply", _c(_k, "a"), make_color_rgb(78, 0, 0));
        at_equal("multiply leaves the others", _c(_k, "s"), make_color_rgb(100, 0, 50));
        rgb_set_brightness(0.5);
        at_equal("brightness", _c(_k, "s"), make_color_rgb(50, 0, 25));
        rgb_set_brightness(1);
        rgb_layer_destroy(_top);
        rgb_layer_destroy(_mid);
        rgb_layer_destroy(_low);
        rgb_layer_clear();
        at_check("clear", !__rgb_compose(_k, 0) && !__rgb_compose(_s, 0));
        rgb_virtual_remove(_s);
        rgb_virtual_remove(_k);
        at_equal("virtual devices", array_length(rgb_devices("ledstrip")), 1);
    })] };
}

function at_suite_effects()
{
    return { name: "effects", c: {}, steps: [at_step("", function()
    {
        var _k = rgb_virtual_add("keyboard"), _s = rgb_virtual_add("ledstrip", 4);
        at_now = function(_d, _e, _ms) { __rgb_compose(_d, _e.__born + _ms); return _d; };
        var _row = function(_d) { var _o = ""; for (var _i = 1; _i <= 10; _i++) _o += string(round(color_get_red(rgb_device_key_color(_d, string(_i mod 10))) / 25.5)) + " "; return _o; };

        var _e = rgb_effect_bar("number_row", 1, { color_full: c_white });
        at_equal("a full bar", _row(at_now(_k, _e, 0)), "10 10 10 10 10 10 10 10 10 10 ");
        _e.value = 0.45;
        at_equal("45%: the fifth is half lit", _row(at_now(_k, _e, 0)), "10 10 10 10 5 0 0 0 0 0 ");
        _e.value = 0;
        at_check("an empty bar lets go of the keyboard", !__rgb_compose(_k, 0));
        _e.value = 7;
        at_equal("more than 1 is full", _row(at_now(_k, _e, 0)), "10 10 10 10 10 10 10 10 10 10 ");
        rgb_effect_stop(_e);
        at_check("stopped", !rgb_effect_is_running(_e) && !__rgb_compose(_k, 0));
        _e = rgb_effect_bar(undefined, 0.5, { color_full: c_lime, color_low: c_red, color_empty: c_navy, device: _s });
        __rgb_compose(_s, 0);
        at_equal("a strip, with its colours", _s.__out, [merge_color(c_red, c_lime, 0.5), merge_color(c_red, c_lime, 0.5), c_navy, c_navy]);
        at_check("only on that device", !__rgb_compose(_k, 0));
        rgb_effect_stop(_e);

        _e = rgb_effect_cooldown("q", 1000, { color_wait: c_red, color_ready: c_white, ready_ms: 200 });
        at_equal("a cooldown starts dark", rgb_device_key_color(at_now(_k, _e, 0), "q"), merge_color(c_black, c_red, 0.15));
        at_equal("half way", rgb_device_key_color(at_now(_k, _e, 500), "q"), merge_color(c_black, c_red, 0.575));
        at_equal("ready: a flash", rgb_device_key_color(at_now(_k, _e, 1000), "q"), c_white);
        at_equal("that fades", rgb_device_key_color(at_now(_k, _e, 1100), "q"), merge_color(c_black, c_white, 0.5));
        rgb_effect_stop(_e);

        _e = rgb_effect_flash(c_white, 1000, { keys: "wasd", times: 2 });
        at_equal("a flash", rgb_device_key_color(at_now(_k, _e, 0), "w"), c_white);
        at_equal("fades", rgb_device_key_color(at_now(_k, _e, 250), "w"), merge_color(c_black, c_white, 0.5));
        at_equal("twice", rgb_device_key_color(at_now(_k, _e, 500), "w"), c_white);
        at_equal("only on its keys", rgb_device_key_color(_k, "e"), c_black);
        rgb_effect_stop(_e);

        _e = rgb_effect_pulse(c_white, { period: 1000, keys: ["w"] });
        at_equal("a pulse at its brightest", rgb_device_key_color(at_now(_k, _e, 500), "w"), c_white);
        at_check("and at its darkest", !__rgb_compose(_k, _e.__born + 1000));
        _e.color_other = c_blue;
        at_equal("with another colour", rgb_device_key_color(at_now(_k, _e, 1000), "w"), c_blue);
        rgb_effect_stop(_e);

        _e = rgb_effect_wave([c_red, c_blue], { waves_per_second: 1, types: "ledstrip", span: 4 / 3 });
        __rgb_compose(_s, _e.__born); // the lights are at 0, 1/3, 2/3 and 1: 0, 1/4, 1/2 and 3/4 of the wave
        at_equal("a wave", _s.__out, [c_red, merge_color(c_red, c_blue, 0.5), c_blue, merge_color(c_blue, c_red, 0.5)]);
        __rgb_compose(_s, _e.__born + 500);
        at_equal("half a wave later", [_s.__out[0], _s.__out[2]], [c_blue, c_red]);
        at_check("only on that type", !__rgb_compose(_k, _e.__born));
        rgb_effect_stop(_e);

        _e = rgb_effect_ripple("g", c_white, { ms: 1000, reach: 1, ring: 0.1 });
        at_equal("a ripple begins at its key", rgb_device_key_color(at_now(_k, _e, 0), "g"), c_white);
        at_equal("and nowhere else", rgb_device_key_color(_k, "numpad_9"), c_black);
        at_now(_k, _e, 400);
        at_check("then it is elsewhere", rgb_device_key_color(_k, "g") == c_black && (rgb_device_key_color(_k, "page_up") != c_black || rgb_device_key_color(_k, "delete") != c_black || rgb_device_key_color(_k, "home") != c_black));
        rgb_effect_stop(_e);

        _e = rgb_effect_custom(function(_t, _x, _y, _led, _dev)
        {
            if (_led == 0) return c_red;
            if (_led == 1) return [c_white, 0.5];
            if (_led == 2) return (_t == 2) ? c_lime : undefined;
            return undefined;
        }, { device: _s, opacity: 1 });
        __rgb_compose(_s, _e.__born + 2000);
        at_equal("your own", _s.__out, [c_red, merge_color(c_black, c_white, 0.5), c_lime, c_black]);
        _e.opacity = 0;
        at_check("an effect's opacity", !__rgb_compose(_s, _e.__born));
        rgb_layer_clear();
        at_check("clearing a layer stops its effects", !_e.running);

        rgb_set_key("w", c_blue);
        _e = rgb_effect_flash(c_red, 1000);
        at_equal("over the paint of its layer", rgb_device_key_color(at_now(_k, _e, 500), "w"), merge_color(c_blue, c_red, 0.5));
        rgb_layer_clear();
        rgb_virtual_remove(_k);
        rgb_virtual_remove(_s);
    })] };
}

#endregion

#region OpenRGB

function at_on_event(_type, _backend, _message)
{
    array_push(global.at.events, _type);
    if (_type == RgbEvent.Error) array_push(global.at.errors, _message);
}

function at_start(_options)
{
    rgb_stop();
    rgb_layer_clear();
    global.at.events = [];
    global.at.errors = [];
    _options.name = "GMRGB autotest";
    _options.on_event = at_on_event;
    _options.openrgb_port = AT_ORGB + (_options[$ "port_add"] ?? 0);
    if (struct_exists(_options, "port_add")) struct_remove(_options, "port_add");
    _options.chroma_port = AT_CHROMA;
    if (!struct_exists(_options, "retry_seconds")) _options.retry_seconds = 1;
    rgb_start(_options);
}

function at_count_event(_type)
{
    var _n = 0;
    for (var _i = 0; _i < array_length(global.at.events); _i++) if (global.at.events[_i] == _type) _n++;
    return _n;
}

/// One version of the protocol, byte by byte
function at_suite_openrgb(_protocol)
{
    return { name: "OpenRGB " + string(_protocol), c: { p: _protocol, f: undefined, g: undefined, t: 0 }, steps: [
        at_step("it connects and lists the devices", function()
        {
            f = new FakeOpenRgb(AT_ORGB, p);
            g = f.golden;
            global.at.net = [f.net];
            at_check("the fake server listens", f.net.server >= 0);
            at_start({ backends: ["openrgb"], openrgb_protocol: p, release_ms: 100 });
        }, function() { return rgb_backend_state("openrgb") == "ready"; }, 8000),
        at_after("nothing more is asked while nothing is painted", undefined, 300, function()
        {
            // A server of version 0 doesn't answer the version question; the game then asks in its way
            at_equal("hello and list", f.log, g.hello + g.ask_list);
            return array_length(f.errors) == 0 && f.net.connects == 1;
        }),
        at_step("", function()
        {
            var _d = rgb_devices();
            _d = array_filter(_d, function(_v) { return _v.backend == "openrgb"; });
            at_equal("three devices", array_length(_d), 3);
            at_equal("types", _d[0].type + "," + _d[1].type + "," + _d[2].type, "keyboard,mouse,ledstrip");
            at_equal("names", _d[0].name + "," + _d[1].name + "," + _d[2].name, "Fake Keyboard,Fake Mouse,Fake Strip");
            at_equal("maker", _d[0].vendor, (p >= 1) ? "Fake" : "");
            at_equal("lights", string(_d[0].led_count) + "," + string(_d[1].led_count) + "," + string(_d[2].led_count), "13,1,5");
            at_equal("a light's name, in UTF-8", _d[0].led_names[11], "Key: Ñ");
            at_equal("only Direct may be used", [_d[0].controllable, _d[1].controllable, _d[2].controllable], [true, false, true]);
            at_equal("zones", [_d[0].zones[1].name, _d[0].zones[1].first, _d[0].zones[1].count, _d[2].zones[1].name, _d[2].zones[1].first, _d[2].zones[1].count], ["Logo", 12, 1, "Right", 2, 3]);
            at_equal("an unknown key is where the keyboard's map says", [_d[0].__x[11], _d[0].__y[11]], [3.5 / 5, 1.5 / 5]);
            f.clear();
            rgb_set_key("w", c_red);
        }),
        at_step("the keyboard is taken and lit", undefined, function() { return f.frames >= 1; }),
        at_after("", function() {}, 250, function()
        {
            at_equal("reads it again, sets Direct, sends the colours once", f.log, g.take_keyboard + g.red_w);
            f.clear();
            rgb_clear_keys("w");
            rgb_set_keys("wasd", c_aqua);
            return true;
        }),
        at_after("", undefined, 250, function()
        {
            at_equal("other colours: one packet", f.log, g.wasd);
            f.clear();
            rgb_set_zone(rgb_devices("ledstrip")[0].backend == "openrgb" ? rgb_devices("ledstrip")[0] : rgb_devices("ledstrip")[1], "Right", make_color_rgb(1, 2, 3));
            return true;
        }),
        at_after("", undefined, 250, function()
        {
            at_equal("the strip joins in", f.log, g.take_strip + g.strip_right);
            at_check("both are in Direct", f.mode(0) == 0 && f.mode(2) == 0 && f.color(0, 5) == c_aqua);
            f.clear();
            rgb_native_guard_stop(true); // what it would do if the game died now
            __rgb().guard = false;
            return true;
        }),
        at_step("the guard connects by itself", undefined, function() { return f.net.connects == 2 && string_length(f.log) >= string_length(g.guard); }),
        at_after("", undefined, 200, function()
        {
            at_equal("and gives both back", f.log, g.guard);
            at_check("as they were", f.as_before(0) && f.as_before(2));
            f.clear();
            rgb_clear_keys("wasd");
            return true;
        }),
        at_after("", undefined, 400, function()
        {
            at_equal("the keyboard is given back when nothing is on it", f.log, g.keyboard_back);
            at_check("as it was", f.as_before(0));
            f.clear();
            rgb_set_keys("wasd", c_aqua);
            return true;
        }),
        at_after("", undefined, 250, function()
        {
            at_equal("taken again", f.log, g.take_keyboard + g.wasd);
            at_equal("the guard is watching", rgb_native_guard_running(), true);
            f.clear();
            rgb_stop();
            return true;
        }),
        at_step("rgb_stop closes the connection", undefined, function() { return f.net.disconnects == 2; }),
        at_after("", undefined, 300, function()
        {
            at_equal("after giving everything back", f.log, g.keyboard_back + g.strip_back);
            at_check("everything as it was", f.as_before(0) && f.as_before(1) && f.as_before(2));
            at_equal("the server had no complaint", f.errors, []);
            at_equal("nor the library", global.at.errors, []);
            at_check("no other connection: the guard had nothing to do", f.net.connects == 2 && !rgb_native_guard_running());
            f.destroy();
            return true;
        }),
    ] };
}

function at_suite_openrgb_life()
{
    return { name: "OpenRGB over time", c: { f: undefined, t: 0, n: 0, b: undefined, id: 0 }, steps: [
        at_step("painted before there is anyone to show it", function()
        {
            global.at.net = [];
            at_start({ backends: ["openrgb"], fps: 20, release_ms: 100 });
            rgb_set_keys("wasd", c_aqua);
            t = current_time;
        }, function() { return current_time - t > 2500; }),
        at_step("OpenRGB opens later: the lights come on by themselves", function()
        {
            at_equal("state", rgb_backend_state("openrgb"), "searching");
            at_equal("nobody there is not an error", global.at.errors, []);
            f = new FakeOpenRgb(AT_ORGB, 5);
            global.at.net = [f.net];
        }, function() { return f.color(0, 5) == c_aqua && f.mode(0) == 0; }, 8000),
        at_after("", function() { rgb_effect_wave([c_red, c_blue], {}); f.clear(); t = current_time; }, 2000, function()
        {
            var _n = 0;
            for (var _i = 0; _i < array_length(f.packets); _i++) if (f.packets[_i].packet == 1050 && f.packets[_i].device == 0) _n++;
            var _fps = _n * 1000 / (current_time - t);
            var _real = global.at.frames * 1000 / (current_time - t);
            // A busy computer draws in bursts, and the limit drops the frames that come too close together
            at_check("an animation at fps 20 sends about 20 a second", _fps > ((_real > 50) ? 14 : 0.4 * min(20, _real)) && _fps < 22, string(_fps) + ", the game at " + string(_real));
            id = rgb_devices("keyboard")[0].uid;
            return true;
        }),
        at_after("", function() { rgb_layer_clear(); rgb_set_key("w", c_red); }, 400, function() { f.clear(); n = f.net.connects; f.tell_changed(); return true; }),
        at_after("", undefined, 600, function()
        {
            var _g = f.golden;
            // It may be in the middle of nothing else: list, hold the keyboard again, send its colours
            at_check("the devices changed: read again", string_pos(_g.ask_list, f.log) == 1, f.log);
            at_check("and lit again", string_pos(_g.red_w, f.log) > 0 && f.color(0, 5) == c_red, f.log);
            at_check("the same device keeps its uid", rgb_devices("keyboard")[0].uid == id);
            return f.net.connects == n;
        }),
        at_after("rgb_pause gives the lights back", function() { rgb_pause(); }, 400, function() { return f.as_before(0) && f.as_before(2); }),
        at_after("rgb_resume takes them again", function() { rgb_resume(); }, 400, function() { return f.color(0, 5) == c_red && f.mode(0) == 0; }),
        at_step("the connection breaks", function() { n = f.net.connects; f.net.drop(); }, function() { return at_count_event(RgbEvent.BackendLost) == 1; }, 14000),
        at_step("it connects again and lights it", undefined, function() { return f.net.connects == n + 1 && rgb_backend_state("openrgb") == "ready" && rgb_devices("keyboard")[0].active; }, 8000),
        at_after("still the player's own colours at the end, not the game's", undefined, 300, function()
        {
            rgb_stop();
            return true;
        }),
        at_after("", undefined, 500, function()
        {
            at_check("as before the game", f.as_before(0) && f.as_before(2));
            at_equal("no complaints", f.errors, []);
            return true;
        }),
        at_after("a game that destroys every object", function()
        {
            at_start({ backends: ["openrgb"], release_ms: 100 });
            with (obj_gmrgb) instance_destroy();
            rgb_set_key("w", c_red);
        }, 1500, function() { return f.color(0, 5) == c_red; }),
        at_after("the number of devices changed and nobody said so", function()
        {
            f.golden = variable_clone(f.golden);
            f.golden.count = "02000000";
        }, 7000, function()
        {
            var _n = array_length(array_filter(rgb_devices(), function(_v) { return _v.backend == "openrgb"; }));
            rgb_stop();
            return _n == 2;
        }),
        at_step("", function() { f.destroy(); }),
    ] };
}

function at_suite_openrgb_failures()
{
    return { name: "OpenRGB failures", c: { f: undefined, s: undefined }, steps: [
        at_step("a server that stops talking is dropped", function()
        {
            f = new FakeOpenRgb(AT_ORGB, 5);
            global.at.net = [f.net];
            f.silent = true; // not even a version: taken for protocol 0, and then silence
            at_start({ backends: ["openrgb"] });
        }, function() { return at_count_event(RgbEvent.BackendLost) >= 1; }, 16000),
        at_step("another program on that port", function()
        {
            rgb_stop();
            f.destroy();
            s = new FakeServer(AT_ORGB + 100, function(_socket, _stream)
            {
                var _b = fake_unhex("485454502f312e31203430302042616420526571756573740d0a0d0a"); // HTTP/1.1 400 Bad Request
                network_send_raw(_socket, _b, buffer_get_size(_b));
                buffer_delete(_b);
                _stream.from = _stream.used;
            });
            global.at.net = [s];
            at_start({ backends: ["openrgb"], port_add: 100 });
        }, function() { return at_count_event(RgbEvent.BackendLost) >= 1 && rgb_backend_state("openrgb") == "searching"; }, 6000),
        at_step("a device whose data is cut short", function()
        {
            rgb_stop();
            s.destroy();
            f = new FakeOpenRgb(AT_ORGB + 200, 5);
            global.at.net = [f.net];
            // It says it has more lights than there are
            buffer_poke(f.devices[0].b, f.devices[0].colors_at - 2, buffer_u16, 60000);
            at_start({ backends: ["openrgb"], port_add: 200 });
            rgb_set_all(c_red);
        }, function() { return rgb_backend_state("openrgb") == "ready" && f.color(2, 0) == c_red; }, 6000),
        at_step("", function()
        {
            var _d = array_filter(rgb_devices(), function(_v) { return _v.backend == "openrgb"; });
            at_check("it is listed but left alone, and the others work", array_length(_d) == 3 && !_d[0].controllable && _d[2].active);
            at_equal("and reported", array_length(global.at.errors) > 0 ? global.at.errors[0] : "", "the data of device 0 can't be read");
            rgb_stop();
        }),
        at_after("every way of cutting it short", undefined, 300, function()
        {
            // At each of its bytes: nothing may crash, and nothing may be taken for good
            var _d = f.golden.devices[0], _n = string_length(_d.hex) div 2, _bad = 0;
            var _b = fake_unhex(_d.hex);
            for (var _i = 0; _i < _d.colors_at + 4 * _d.count; _i++)
            {
                buffer_poke(_b, 0, buffer_u32, _i);
                if (!is_undefined(__rgb_orgb_read_controller(new __RgbReader(_b, 0, _i), 5))) _bad++;
            }
            buffer_poke(_b, 0, buffer_u32, _n);
            if (is_undefined(__rgb_orgb_read_controller(new __RgbReader(_b, 0, _n), 5))) _bad++;
            buffer_delete(_b);
            f.destroy();
            return _bad == 0;
        }),
    ] };
}

#endregion

#region Chroma

function at_suite_chroma(_sid, _chunked)
{
    return { name: "Chroma" + ((_sid == "") ? "" : " with " + _sid + ", chunked"), c: { sid: _sid, chunked: _chunked, f: undefined, g: undefined, t: 0, path: "/chromasdk" + _sid }, steps: [
        at_step("the service is found", function()
        {
            g = rgb_golden_chroma();
            f = new FakeChroma(AT_CHROMA);
            f.sid = sid;
            f.chunked = chunked;
            global.at.net = [f];
            at_check("the fake service listens", f.root.server >= 0 && f.session.server >= 0);
            at_start({ backends: ["chroma"], description: "A \"test\" with ñ", author: "GMRGB", contact: "none", release_ms: 100 });
        }, function() { return rgb_backend_state("chroma") == "ready"; }, 6000),
        at_after("no session while nothing is painted", undefined, 300, function()
        {
            at_equal("six kinds of device", string_join_ext(",", array_map(array_filter(rgb_devices(), function(_v) { return _v.backend == "chroma"; }), function(_v) { return _v.type; })), "keyboard,mouse,mousemat,headset,keypad,light");
            return f.sessions == 0 && array_length(f.requests) == 1 && f.requests[0].line == "GET /razer/chromasdk";
        }),
        at_step("painted: a session opens and the keyboard is lit", function() { rgb_set_key("w", c_red); }, function() { return struct_exists(f.shown, "keyboard"); }),
        at_step("", function()
        {
            at_equal("the request that opens it", f.last("POST /razer/chromasdk").body, g.open);
            at_equal("its length is in bytes", string_pos("\r\nContent-Length: " + string(string_byte_length(g.open)), f.last("POST /razer/chromasdk").head) > 0, true);
            at_equal("the keyboard's colours", f.shown.keyboard, g.red_w);
            at_equal("only the keyboard", array_length(struct_get_names(f.shown)), 1);
            rgb_set_keys("wasd", make_color_rgb(1, 2, 3));
            var _k = array_filter(rgb_devices("keyboard"), function(_v) { return _v.backend == "chroma"; });
            rgb_set_led(_k[0], "logo", c_white);
        }),
        at_step("other keys and the logo", undefined, function() { return f.shown.keyboard == g.wasd_logo; }),
        at_step("every other kind of device", function()
        {
            rgb_layer_clear();
            var _d = array_filter(rgb_devices("mouse"), function(_v) { return _v.backend == "chroma"; });
            rgb_set_led(_d[0], "Logo", c_blue);
            rgb_set_type("mousemat", c_blue);
            rgb_set_type("headset", c_blue);
            rgb_set_type("keypad", c_blue);
            rgb_set_type("light", c_blue);
            // The game stands still for longer than release_ms, as when it loads a level: the keyboard must be let go all the same
            for (var _t = get_timer(), _limit = 0; get_timer() - _t < 200000 && _limit < 100000000; _limit++) {}
        }, function() { return array_length(struct_get_names(f.shown)) == 6; }),
        at_step("the keyboard, with nothing on it, is let go", undefined, function() { return f.shown.keyboard == g.none; }),
        at_after("", undefined, 400, function()
        {
            at_equal("mouse", f.shown.mouse, g.mouse_logo);
            at_equal("mouse mat", f.shown.mousepad, g.mousepad);
            at_equal("headset", f.shown.headset, g.headset);
            at_equal("keypad", f.shown.keypad, g.keypad);
            at_equal("Chroma Link", f.shown.chromalink, g.chromalink);
            f.clear();
            return true;
        }),
        at_after("", undefined, 3500, function()
        {
            var _n = f.count("PUT " + path + "/heartbeat");
            var _seconds = (current_time - global.at.started) / 1000; // 3.5, or more on a slow computer
            at_check("a heartbeat every second", _n >= 3 && _n <= _seconds + 1, string(_n) + " in " + string(_seconds) + " s");
            at_equal("its body", string_pos("{\"tick\":", f.last("PUT " + path + "/heartbeat").body), 1);
            var _m = f.count("PUT " + path + "/mouse");
            at_check("the colours are sent again every second, not every frame", _m >= 3 && _m <= _seconds + 1, string(_m) + " in " + string(_seconds) + " s");
            return true;
        }),
        at_after("", function()
        {
            // The service takes its time: only one request of each device may be on its way
            rgb_layer_clear();
            rgb_effect_wave([c_red, c_blue], { types: "keyboard" });
            f.hold = true;
            f.clear();
        }, 800, function() { at_check("a slow service isn't flooded", f.count("PUT " + path + "/keyboard") <= 1 && f.most_waiting <= 1, f.most_waiting); f.release(); return true; }),
        at_after("", function() { rgb_layer_clear(); rgb_effect_wave([c_red, c_blue]); f.clear(); t = current_time; }, 2000, function()
        {
            // Six kinds at once, and the keyboard is as smooth as alone. The fake service lives in the same game, so an answer takes two frames
            var _n = f.count("PUT " + path + "/keyboard") * 1000 / (current_time - t), _real = global.at.frames * 1000 / (current_time - t);
            at_check("an animation on every device doesn't slow the keyboard down", _n > min(12, _real * 0.2), string(_n) + ", the game at " + string(_real));
            return true;
        }),
        at_step("nothing painted: the session is closed", function() { rgb_layer_clear(); t = current_time; }, function() { return !f.open && f.closed_at > 0; }),
        at_after("", undefined, 300, function()
        {
            at_check("with a DELETE", !is_undefined(f.last("DELETE " + path)));
            at_equal("one session so far", f.sessions, 1);
            return true;
        }),
        at_step("painted again: another session", function() { rgb_set_key("w", c_red); }, function() { return f.sessions == 2 && struct_exists(f.shown, "keyboard"); }),
        at_step("the service forgets the session: another one", function() { f.open = false; }, function() { return f.sessions == 3 && struct_exists(f.shown, "keyboard"); }, 6000),
        at_step("rgb_stop closes it", function() { rgb_stop(); }, function() { return !f.open; }),
        at_after("", undefined, 300, function()
        {
            at_equal("the service had no complaint", f.errors, []);
            at_equal("nor the library", global.at.errors, []);
            return !rgb_native_guard_running();
        }),
        at_step("without the guard", function()
        {
            at_start({ backends: ["chroma"], guard: false });
            rgb_set_key("w", c_red);
        }, function() { return f.open && struct_exists(f.shown, "keyboard"); }, 6000),
        at_step("rgb_stop closes it too", function() { at_check("no guard", !rgb_native_guard_running()); rgb_stop(); }, function() { return !f.open; }),
        at_step("", function() { f.destroy(); }),
    ] };
}

function at_suite_chroma_failures()
{
    return { name: "Chroma failures", c: { f: undefined, t: 0 }, steps: [
        at_after("nobody there", function() { global.at.net = []; at_start({ backends: ["chroma"] }); rgb_set_key("w", c_red); }, 2500, function()
        {
            at_equal("not an error", global.at.errors, []);
            return rgb_backend_state("chroma") == "searching";
        }),
        at_step("the service starts later", function() { f = new FakeChroma(AT_CHROMA); global.at.net = [f]; }, function() { return f.open && struct_exists(f.shown, "keyboard"); }, 8000),
        at_step("it stops answering", function() { f.mute = true; }, function() { return at_count_event(RgbEvent.BackendLost) == 1; }, 14000),
        at_step("and comes back", function() { f.mute = false; f.shown = {}; }, function() { return f.open && struct_exists(f.shown, "keyboard"); }, 8000),
        at_step("", function() { rgb_stop(); }),
        at_after("", undefined, 400, function() { f.destroy(); return true; }),
        at_step("", function()
        {
            at_equal("a chunk's size", __RgbHttp_hex_test("1aF"), 431);
            rgb_stop();
        }),
    ] };
}

function __RgbHttp_hex_test(_t)
{
    return new __RgbHttp("127.0.0.1", 1, function() {}).__hex(_t);
}

#endregion

#region Logitech and the end

function at_logitech_log()
{
    var _path = "gmrgb_autotest_logitech.txt"; // GMRGB_FAKE_LOGITECH_LOG points at it, in the save folder
    if (!file_exists(_path)) return "";
    var _b = buffer_load(_path), _t = buffer_read(_b, buffer_text);
    buffer_delete(_b);
    return string_replace_all(_t, "\r", "");
}

function at_suite_logitech()
{
    return { name: "Logitech", c: { n: 0 }, steps: [
        at_after("", function() { at_start({ backends: ["logitech"], logitech_dll: environment_get_variable("GMRGB_FAKE_LOGITECH"), release_ms: 100 }); }, 400, function()
        {
            at_equal("ready", rgb_backend_state("logitech"), "ready");
            at_equal("the SDK isn't started while nothing is painted", at_logitech_log(), "");
            rgb_set_key("w", c_red);
            rgb_set_key("pause", make_color_rgb(0, 128, 255));
            return true;
        }),
        at_after("", undefined, 1000, function()
        {
            var _l = at_logitech_log();
            at_check("started with the game's name, then the keyboards", string_pos("init GMRGB autotest\ntarget 4\n", _l) == 1, string_copy(_l, 1, 60));
            at_check("W red", string_pos("key 17 100 0 0\n", _l) > 0);
            at_check("Pause blue, in percent", string_pos("key 69 0 50 100\n", _l) > 0);
            at_check("the others dark", string_pos("key 30 0 0 0\n", _l) > 0 && string_pos("key 1048561 0 0 0\n", _l) > 0);
            n = string_length(_l);
            rgb_set_key("w", c_lime);
            return true;
        }),
        at_after("", undefined, 300, function()
        {
            at_equal("then only what changes", string_delete(at_logitech_log(), 1, n), "target 4\nkey 17 0 100 0\n");
            n = string_length(at_logitech_log());
            rgb_set_type("light", c_white);
            return true;
        }),
        at_after("", undefined, 300, function()
        {
            at_equal("the other devices", string_delete(at_logitech_log(), 1, n), "target 3\nlighting 100 100 100\n");
            n = string_length(at_logitech_log());
            rgb_layer_clear();
            return true;
        }),
        at_after("", undefined, 500, function()
        {
            var _l = string_delete(at_logitech_log(), 1, n);
            at_check("nothing painted: the SDK gives the lights back", string_pos("shutdown\n", _l) > 0, _l);
            n = string_length(at_logitech_log());
            rgb_set_key("w", c_lime);
            return true;
        }),
        at_after("", undefined, 1000, function()
        {
            at_check("painted again: started again", string_pos("init GMRGB autotest\ntarget 4\n", string_delete(at_logitech_log(), 1, n)) == 1);
            n = string_length(at_logitech_log());
            rgb_stop();
            at_equal("rgb_stop", string_delete(at_logitech_log(), 1, n), "shutdown\n");
            at_equal("no complaints", global.at.errors, []);
            return true;
        }),
    ] };
}

function at_suite_no_logitech()
{
    return { name: "Logitech without its DLL", c: {}, steps: [
        at_after("", function() { at_start({ backends: ["logitech"], logitech_dll: "C:\\nowhere\\LogitechLedEnginesWrapper.dll" }); rgb_set_all(c_red); }, 200, function()
        {
            at_equal("off", rgb_backend_state("logitech"), "off");
            at_equal("reported once", array_length(global.at.errors), 1);
            rgb_stop();
            return true;
        }),
    ] };
}

function at_suite_end()
{
    return { name: "options", c: {}, steps: [at_step("", function()
    {
        at_start({ backends: ["openrgb", "nope"], colour: 1 });
        at_equal("wrong options are reported", global.at.errors, ["rgb_start has no option called colour", "unknown backend: nope"]);
        at_check("running", rgb_is_running() && rgb_backend_state("openrgb") == "searching" && rgb_backend_state("chroma") == "off");
        rgb_stop();
        rgb_stop();
        at_check("stopped", !rgb_is_running() && rgb_backend_state("openrgb") == "off" && !instance_exists(obj_gmrgb));
        global.at.net = [];
        // Back to the demo
        var _l = [global.rd.ground, global.rd.abilities, global.rd.alerts, global.rd.cover];
        for (var _i = 0; _i < 4; _i++) { rgb_layer_clear(_l[_i]); _l[_i].visible = true; }
        rd_paint();
    })] };
}

#endregion

#region The crash test

function rgb_crash_begin(_port)
{
    global.crash = { at: -1, quit: environment_get_variable("GMRGB_CRASH_QUIT") != "" };
    rgb_start({ name: "GMRGB crash test", backends: ["openrgb"], openrgb_port: _port, retry_seconds: 1 });
    rgb_layer_clear();
    rgb_effect_wave([c_red, c_blue]);
    show_debug_message("[GMRGB autotest] crash test, port " + string(_port));
}

function rgb_crash_step()
{
    var _list = rgb_devices();
    if (global.crash.at < 0 && array_length(_list) > 0 && _list[0].active) global.crash.at = current_time;
    if (global.crash.quit && global.crash.at >= 0 && current_time - global.crash.at > 4000) game_end();
}

#endregion
