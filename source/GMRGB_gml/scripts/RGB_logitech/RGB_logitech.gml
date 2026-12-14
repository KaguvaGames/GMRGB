// GMRGB: the Logitech backend (Windows, with Logitech G HUB). Logitech's licence doesn't let GMRGB ship its DLL, so this does
// nothing until you give rgb_start the full path of LogitechLedEnginesWrapper.dll (README: "Logitech").
//
// The SDK keeps the player's lighting when it starts (LogiLedInit) and puts it back when it ends (LogiLedShutdown), so it is
// only started while something is painted. It doesn't say which devices there are: they are two here, the keyboards with a
// light in every key, and everything else with one colour.

/// @ignore
function __RgbLogitech() constructor
{
    name = "logitech";
    state = "searching";

    __next_try = -1;
    __loaded = false;
    __started = -1; // when the SDK was started; -1: it isn't
    __shown = [];   // the colours each key has now

    var _names = [], _codes = [], _keys = [];
    var _list = __rgb_keys().list;
    for (var _i = 0; _i < array_length(_list); _i++)
    {
        if (_list[_i].logitech < 0) continue;
        array_push(_names, _list[_i].name);
        array_push(_codes, _list[_i].logitech);
        array_push(_keys, _i);
    }
    array_push(_names, "logo");
    array_push(_codes, 0xFFFF1);
    array_push(_keys, -1);
    __codes = _codes;
    __keyboard = new RgbDevice(name, "keyboard", "Logitech keyboard", _names);
    for (var _i = 0; _i < array_length(_keys); _i++) __keyboard.__keys[_i] = _keys[_i];
    __others = new RgbDevice(name, "light", "Other Logitech lights", ["Everything"]);
    __devices = [__keyboard, __others];
    for (var _i = 0; _i < 2; _i++)
    {
        __devices[_i].vendor = "Logitech";
        __devices[_i].__owner = self;
        __devices[_i].__lay_out();
    }

    static tick = function(_now)
    {
        if (state == "off") return;
        if (!__loaded)
        {
            if (__next_try >= 0 && _now < __next_try) return;
            __next_try = _now + __rgb().opt.retry_seconds * 1000;
            var _path = __rgb().opt.logitech_dll;
            if (_path == "" || !__rgb_has_native() || !rgb_native_logitech_load(_path))
            {
                state = "off"; // trying again wouldn't help
                __rgb_error(name, (_path == "") ? "logitech_dll is missing in rgb_start" : (__rgb_has_native() ? rgb_native_last_error() : "only on Windows"));
                return;
            }
            __loaded = true;
            __next_try = -1;
            state = "ready";
            var _s = __rgb();
            for (var _i = 0; _i < 2; _i++) array_push(_s.devices, __devices[_i]);
            __rgb_event(RgbEvent.BackendReady, name, "Logitech");
            __rgb_event(RgbEvent.DevicesChanged, name, "2 kinds of device");
            return;
        }
        var _wanted = __keyboard.__want || __others.__want;
        if (_wanted && __started < 0 && _now >= __next_try)
        {
            if (rgb_native_logitech_init(__rgb().opt.name)) __started = _now;
            else __next_try = _now + __rgb().opt.retry_seconds * 1000; // G HUB isn't running
        }
        else if (!_wanted && __started >= 0) __end();
        // The SDK asks for a moment between starting and the first colour
        if (__started >= 0 && _now - __started >= 500)
            for (var _i = 0; _i < 2; _i++)
                if (__devices[_i].__want && !__devices[_i].active)
                {
                    __devices[_i].active = true;
                    __devices[_i].__sent = undefined;
                    if (_i == 0) __shown = array_create(__keyboard.led_count, -1);
                }
    }

    static __end = function()
    {
        rgb_native_logitech_shutdown();
        __started = -1;
        __loaded = rgb_native_logitech_load(__rgb().opt.logitech_dll); // shutdown lets go of the DLL
        __keyboard.active = false;
        __others.active = false;
    }

    static take = function(_dev) {} // tick starts the SDK

    /// The SDK only gives everything back at once, so one alone goes dark until the other is given back too
    static give_back = function(_dev)
    {
        if (!_dev.active) return;
        _dev.active = false;
        if (!(__keyboard.__want || __others.__want)) return;
        rgb_native_logitech_target((_dev == __keyboard) ? 4 : 3);
        rgb_native_logitech_lighting(0, 0, 0);
    }

    static show = function(_dev)
    {
        var _percent = function(_c) { return round(_c / 2.55); };
        if (_dev == __others)
        {
            var _c = _dev.__out[0];
            return rgb_native_logitech_target(3) && rgb_native_logitech_lighting(_percent(color_get_red(_c)), _percent(color_get_green(_c)), _percent(color_get_blue(_c)));
        }
        if (!rgb_native_logitech_target(4)) return false;
        for (var _i = 0; _i < _dev.led_count; _i++)
        {
            var _c = _dev.__out[_i];
            if (_c == __shown[_i]) continue;
            rgb_native_logitech_key(__codes[_i], _percent(color_get_red(_c)), _percent(color_get_green(_c)), _percent(color_get_blue(_c)));
            __shown[_i] = _c;
        }
        return true;
    }

    static on_async = function() {}

    static stop = function()
    {
        if (__loaded) rgb_native_logitech_shutdown();
        __loaded = false;
        __started = -1;
        state = "off";
    }
}
