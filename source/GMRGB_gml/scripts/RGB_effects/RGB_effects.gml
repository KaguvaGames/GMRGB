// GMRGB: the effects. Every rgb_effect_ function here starts one and returns it. Its fields (value, color, opacity, ...) can be
// changed while it runs. An effect with an end stops by itself; the others go on until rgb_effect_stop or rgb_layer_clear.
//
// Options every effect takes: layer (an RgbLayer), opacity (0 to 1), and where it shows: keys (names, vk codes or groups), types
// (array of device types) and device (one RgbDevice). Without any it shows on every light of every device.

/// @ignore
function RgbEffect(_options) constructor
{
    layer = _options[$ "layer"] ?? rgb_layer_main();
    opacity = _options[$ "opacity"] ?? 1;
    running = true;   // false once it has ended
    life = -1;        // milliseconds it lasts; -1: until it is stopped
    __types = _options[$ "types"];
    __device = _options[$ "device"];
    __keys = undefined;
    __lights = {};    // device uid -> the lights it covers, in the order of its keys
    __born = __rgb().running ? __rgb().now : current_time;
    __c = c_black;
    if (struct_exists(_options, "keys") && !is_undefined(_options.keys)) __keys = __rgb_key_indexes(_options.keys);
    if (is_string(__types)) __types = [__types];

    static __is_for = function(_dev)
    {
        return (is_undefined(__types) || array_contains(__types, _dev.type)) && (is_undefined(__device) || __device.uid == _dev.uid);
    }

    /// One light for each of the effect's keys (-1 when the device hasn't got it), or every light in order
    static __leds = function(_dev)
    {
        var _a = __lights[$ string(_dev.uid)];
        if (!is_undefined(_a)) return _a;
        if (is_undefined(__keys)) _a = array_create_ext(_dev.led_count, function(_i) { return _i; });
        else
        {
            _a = array_create(array_length(__keys), -1);
            for (var _i = 0; _i < array_length(__keys); _i++) _a[_i] = _dev.__led_of_key[$ string(__keys[_i])] ?? -1;
        }
        __lights[$ string(_dev.uid)] = _a;
        return _a;
    }

    static __draw = function(_dev, _lc, _la, _ms)
    {
        var _leds = __leds(_dev);
        var _n = array_length(_leds);
        for (var _i = 0; _i < _n; _i++)
        {
            if (_leds[_i] < 0) continue;
            // Each effect's own __light sets __c and returns the alpha, for light _leds[_i], the _i-th of _n
            var _a = __light(_dev, _leds[_i], _i, _n, _ms) * opacity;
            __rgb_over(_lc, _la, _leds[_i], __c, _a);
        }
    }
}

/// @ignore
function __rgb_effect_add(_effect)
{
    array_push(_effect.layer.__effects, _effect);
    return _effect;
}

/// @ignore A copy of the options with keys added
function __rgb_effect_options(_options, _keys)
{
    var _o = {};
    var _names = struct_get_names(_options);
    for (var _i = 0; _i < array_length(_names); _i++) _o[$ _names[_i]] = _options[$ _names[_i]];
    if (!is_undefined(_keys)) _o[$ "keys"] = _keys;
    return _o;
}

/// @ignore
function RgbEffectBar(_value, _options) : RgbEffect(_options) constructor
{
    value = _value;
    color_full = _options[$ "color_full"] ?? c_lime;
    color_low = _options[$ "color_low"];
    color_empty = _options[$ "color_empty"];
    static __light = function(_dev, _led, _i, _n, _ms)
    {
        var _v = clamp(value, 0, 1);
        var _lit = clamp(_v * _n - _i, 0, 1);
        __c = is_undefined(color_low) ? color_full : merge_color(color_low, color_full, _v);
        if (is_undefined(color_empty)) return _lit;
        if (_lit < 1) __c = merge_color(color_empty, __c, _lit);
        return 1;
    }
}

/// @desc A bar: health on the number row, ammunition on F1 to F12, progress on a light strip. The last light is dimmed to show parts.
/// Set effect.value (0 to 1) when it changes.
/// Options: color_full (c_lime), color_low (the colour it goes to as it empties; left out, it doesn't change), color_empty (the
/// rest of the bar; left out, it shows what is below), and the common ones.
/// @param {Array, String} _keys In the order it fills; undefined for every light of the devices
/// @param {Real} _value 0 to 1
/// @param {Struct} _options
/// @returns {Struct.RgbEffect}
function rgb_effect_bar(_keys, _value = 1, _options = {})
{
    return __rgb_effect_add(new RgbEffectBar(_value, __rgb_effect_options(_options, _keys)));
}

/// @ignore
function RgbEffectWave(_colors, _options) : RgbEffect(_options) constructor
{
    colors = _colors;
    waves_per_second = _options[$ "waves_per_second"] ?? 0.5;
    span = _options[$ "span"] ?? 1;
    angle = _options[$ "angle"] ?? 0;
    static __light = function(_dev, _led, _i, _n, _ms)
    {
        var _m = array_length(colors);
        if (_m == 0) return 0;
        var _p = (_dev.__x[_led] * dcos(angle) - _dev.__y[_led] * dsin(angle)) / max(0.01, span) - _ms / 1000 * waves_per_second;
        _p = (_p - floor(_p)) * _m;
        var _k = min(floor(_p), _m - 1);
        __c = merge_color(colors[_k], colors[(_k + 1) mod _m], _p - _k);
        return 1;
    }
}

/// @desc Colours that travel across the devices, for a menu or a won level. Without an end.
/// Options: waves_per_second (0.5; negative goes the other way), span (1: how many widths of a keyboard the colours take), angle (0: to
/// the right, 90: up), and the common ones.
/// @param {Array<Constant.Color>} _colors They repeat, melting into each other
/// @param {Struct} _options
/// @returns {Struct.RgbEffect}
function rgb_effect_wave(_colors, _options = {})
{
    return __rgb_effect_add(new RgbEffectWave(_colors, _options));
}

/// @ignore
function RgbEffectFlash(_color, _length, _options) : RgbEffect(_options) constructor
{
    color = _color;
    life = max(1, _length);
    times = max(1, _options[$ "times"] ?? 1);
    static __light = function(_dev, _led, _i, _n, _ms)
    {
        __c = color;
        var _p = _ms / life * times;
        return 1 - (_p - floor(_p));
    }
}

/// @desc A flash that fades away: damage, a level up.
/// Options: times (1: how many flashes in that time) and the common ones.
/// @param {Constant.Color} _color
/// @param {Real} _ms How long it lasts
/// @param {Struct} _options
/// @returns {Struct.RgbEffect}
function rgb_effect_flash(_color, _ms = 400, _options = {})
{
    return __rgb_effect_add(new RgbEffectFlash(_color, _ms, _options));
}

/// @ignore
function RgbEffectPulse(_color, _options) : RgbEffect(_options) constructor
{
    color = _color;
    color_other = _options[$ "color_other"];
    period = max(1, _options[$ "period"] ?? 1500);
    static __light = function(_dev, _led, _i, _n, _ms)
    {
        var _p = 0.5 - 0.5 * dcos(360 * _ms / period);
        __c = is_undefined(color_other) ? color : merge_color(color_other, color, _p);
        return is_undefined(color_other) ? _p : 1;
    }
}

/// @desc Light that comes and goes like breathing: low health, a key to press. Without an end.
/// Options: period (1500: milliseconds of one breath), color_other (the colour in between; left out, it shows what is below), and
/// the common ones.
/// @param {Constant.Color} _color
/// @param {Struct} _options
/// @returns {Struct.RgbEffect}
function rgb_effect_pulse(_color, _options = {})
{
    return __rgb_effect_add(new RgbEffectPulse(_color, _options));
}

/// @ignore
function RgbEffectRipple(_key, _color, _options) : RgbEffect(_options) constructor
{
    color = _color;
    reach = _options[$ "reach"] ?? 0.8;
    ring = max(0.01, _options[$ "ring"] ?? 0.12);
    life = max(1, _options[$ "ms"] ?? 800);
    __from = __rgb_key_index(_key);
    static __light = function(_dev, _led, _i, _n, _ms)
    {
        var _at = (__from >= 0) ? _dev.__led_of_key[$ string(__from)] : undefined;
        var _x = is_undefined(_at) ? 0.5 : _dev.__x[_at];
        var _y = is_undefined(_at) ? 0 : _dev.__y[_at];
        __c = color;
        var _d = abs(point_distance(_x, _y, _dev.__x[_led], _dev.__y[_led]) - _ms / life * reach);
        return max(0, 1 - _d / ring) * (1 - _ms / life);
    }
}

/// @desc A ring that runs out from a key: a hit, a key press.
/// Options: ms (800: how long it lasts), reach (0.8: how far it gets, in keyboard widths), ring (0.12: how wide the ring is), and the common ones.
/// @param {String, Real} _key Where it starts; devices without that key start it in the middle
/// @param {Constant.Color} _color
/// @param {Struct} _options
/// @returns {Struct.RgbEffect}
function rgb_effect_ripple(_key, _color, _options = {})
{
    return __rgb_effect_add(new RgbEffectRipple(_key, _color, _options));
}

/// @ignore
function RgbEffectCooldown(_length, _options) : RgbEffect(_options) constructor
{
    color_wait = _options[$ "color_wait"] ?? c_red;
    color_ready = _options[$ "color_ready"] ?? c_white;
    wait_ms = max(1, _length);
    ready_ms = max(0, _options[$ "ready_ms"] ?? 300);
    life = wait_ms + ready_ms;
    static __light = function(_dev, _led, _i, _n, _ms)
    {
        if (_ms >= wait_ms)
        {
            __c = color_ready;
            return 1 - (_ms - wait_ms) / max(1, ready_ms);
        }
        // Several keys fill one after the other, like a bar; a single one brightens
        var _p = clamp(_ms / wait_ms * _n - _i, 0, 1);
        __c = merge_color(c_black, color_wait, 0.15 + 0.85 * _p);
        return 1;
    }
}

/// @desc A cooldown on the key of an ability: it starts dark, gets brighter as it recovers, and flashes when it is ready. Then the
/// effect ends and the key shows what is below. With several keys they fill one after the other.
/// Options: color_wait (c_red), color_ready (c_white), ready_ms (300: how long the flash takes), and the common ones.
/// @param {Array, String, Real} _keys
/// @param {Real} _ms How long the ability takes to recover
/// @param {Struct} _options
/// @returns {Struct.RgbEffect}
function rgb_effect_cooldown(_keys, _ms, _options = {})
{
    return __rgb_effect_add(new RgbEffectCooldown(_ms, __rgb_effect_options(_options, _keys)));
}

/// @ignore
function RgbEffectCustom(_function, _options) : RgbEffect(_options) constructor
{
    life = _options[$ "ms"] ?? -1;
    __paint_light = _function;
    static __light = function(_dev, _led, _i, _n, _ms)
    {
        var _r = __paint_light(_ms / 1000, _dev.__x[_led], _dev.__y[_led], _led, _dev);
        if (is_undefined(_r)) return 0;
        if (is_array(_r))
        {
            __c = _r[0];
            return clamp(_r[1], 0, 1);
        }
        __c = _r;
        return 1;
    }
}

/// @desc Your own effect. The function is called for every light of every frame with (seconds since it started, x, y, light, device): x goes
/// from 0 (left) to 1 (right) and y down in the same unit. It returns a colour, [colour, alpha], or undefined to leave the light as it is.
/// Options: ms (how long it lasts; left out, until it is stopped) and the common ones.
/// @param {Function} _function
/// @param {Struct} _options
/// @returns {Struct.RgbEffect}
function rgb_effect_custom(_function, _options = {})
{
    return __rgb_effect_add(new RgbEffectCustom(_function, _options));
}

/// @desc Stops an effect. Stopping it twice does nothing.
/// @param {Struct.RgbEffect} _effect
function rgb_effect_stop(_effect)
{
    _effect.running = false;
    var _e = _effect.layer.__effects;
    for (var _i = array_length(_e) - 1; _i >= 0; _i--) if (_e[_i] == _effect) array_delete(_e, _i, 1);
}

/// @desc Whether an effect is still going.
/// @param {Struct.RgbEffect} _effect
/// @returns {Bool}
function rgb_effect_is_running(_effect)
{
    return _effect.running;
}
