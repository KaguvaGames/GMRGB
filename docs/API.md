# GMRGB API

Written by `tools/make_api_docs.py` from the comments in the scripts; edit those, not this file.

## RGB

Start and stop, devices, layers and painting.

### enum RgbBlend

| Member | Value | |
|---|---|---|
| Normal | 0 | Covers what is below, as much as its alpha says |
| Add | 1 | Adds its light |
| Multiply | 2 | Darkens and tints what is below |
| Max | 3 | Whichever is brighter, for each of red, green and blue |

### enum RgbEvent

| Member | Value | |
|---|---|---|
| BackendReady | 0 | A lighting program answered |
| BackendLost | 1 | It stopped answering. It is tried again by itself |
| DevicesChanged | 2 | The list of devices is another one |
| Error | 3 | Something was refused; the message says what |

### rgb_start

`rgb_start(options = {})`

Starts looking for lighting programs, and keeps looking: the player may open one later. Changes no light by itself. The options, all of which can be left out, are in docs/GUIDE.md: name, description, author, contact, backends, fps, brightness, retry_seconds, release_ms, guard, on_event, openrgb_host, openrgb_port, openrgb_protocol, openrgb_modes, chroma_host, chroma_port and logitech_dll.

- `options` (Struct)

### rgb_stop

`rgb_stop()`

Gives every light back and closes the connections. Called by itself at the end of the game. What was painted stays in the layers: after another rgb_start it comes back.

### rgb_is_running

`rgb_is_running()`

Whether rgb_start was called.

Returns `Bool`

### rgb_pause

`rgb_pause()`

Gives the lights back for now, for example when the game's window loses focus. What is painted is kept.

### rgb_resume

`rgb_resume()`

Takes the lights again after rgb_pause.

### rgb_set_brightness

`rgb_set_brightness(brightness)`

How bright everything is, from 0 to 1. For the game's options screen.

- `brightness` (Real)

### rgb_backend_state

`rgb_backend_state(backend)`

What a lighting program is doing: "off" (not used), "searching" (it doesn't answer: not installed or not running), "connecting" or "ready".

- `backend` (String) "openrgb", "chroma" or "logitech"

Returns `String`

### rgb_last_error

`rgb_last_error()`

The last thing that went wrong, or "".

Returns `String`

### struct RgbDevice

`new RgbDevice(backend, type, name, led_names)`

@ignore A device. The fields without "__" are for reading

### rgb_devices

`rgb_devices(type = "")`

The devices found, controllable or not, and the virtual ones. Each is an RgbDevice struct with uid, backend, type, name, vendor, controllable, led_names, led_count, zones and active. With Razer Chroma the six kinds of device are always listed: its service can't tell which ones are plugged in.

- `type` (String) Only this type ("keyboard", "mouse", ...); "" for all

Returns `Array<Struct.RgbDevice>`

### rgb_virtual_add

`rgb_virtual_add(type = "keyboard", leds = 1)`

Adds a device that is only in the game, with the same colours a real one would get: for an on-screen keyboard, or to work without hardware. See rgb_draw_keyboard.

- `type` (String) "keyboard" has every key; for any other type give the number of lights
- `leds` (Real) Number of lights, when it isn't a keyboard

Returns `Struct.RgbDevice`

### rgb_virtual_remove

`rgb_virtual_remove(device)`

Removes a device made with rgb_virtual_add.

- `device` (Struct.RgbDevice)

### rgb_device_color

`rgb_device_color(device, led)`

The colour a light of a device has now.

- `device` (Struct.RgbDevice)
- `led` (Real) From 0 to led_count - 1

Returns `Constant.Color`

### rgb_device_key_color

`rgb_device_key_color(device, key)`

The colour a key has now on a device.

- `device` (Struct.RgbDevice)
- `key` (String, Real)

Returns `Constant.Color` undefined when the device hasn't got that key

### struct RgbLayer

`new RgbLayer(priority, blend, opacity)`

@ignore Made by rgb_layer_create

### rgb_layer_create

`rgb_layer_create(priority = 0, blend = RgbBlend.Normal, opacity = 1)`

A new layer. Layers are stacked: higher priorities cover lower ones, and of two equal ones the newer is on top. Everything that is painted without naming a layer goes to the first one, with priority 0.

- `priority` (Real)
- `blend` (Enum.RgbBlend)
- `opacity` (Real) 0 to 1

Returns `Struct.RgbLayer` With the fields blend, opacity and visible, which can be changed at any time

### rgb_layer_main

`rgb_layer_main()`

The first layer, where everything goes that names no other.

Returns `Struct.RgbLayer`

### rgb_layer_set_priority

`rgb_layer_set_priority(layer, priority)`

Changes a layer's priority.

- `layer` (Struct.RgbLayer)
- `priority` (Real)

### rgb_layer_clear

`rgb_layer_clear(layer = undefined)`

Removes everything painted on a layer and stops its effects.

- `layer` (Struct.RgbLayer) The first one when left out

### rgb_layer_destroy

`rgb_layer_destroy(layer)`

Removes a layer. The first one is only cleared.

- `layer` (Struct.RgbLayer)

### rgb_set_key

`rgb_set_key(key, color, alpha = 1, layer = undefined)`

Paints a key on every keyboard that has it. On a layer the most specific paint wins: a light over a key, over a zone, over a device, over a type, over everything.

- `key` (String, Real) A name, a character or a vk code
- `color` (Constant.Color)
- `alpha` (Real) 0 to 1: how much it covers the layers below
- `layer` (Struct.RgbLayer)

### rgb_set_keys

`rgb_set_keys(keys, color, alpha = 1, layer = undefined)`

Paints several keys.

- `keys` (Array, String) Names, vk codes or groups ("wasd", "number_row"; see rgb_key_groups)
- `color` (Constant.Color)
- `alpha` (Real)
- `layer` (Struct.RgbLayer)

### rgb_clear_keys

`rgb_clear_keys(keys, layer = undefined)`

Takes the paint off keys, so that what is below shows again.

- `keys` (Array, String, Real)
- `layer` (Struct.RgbLayer)

### rgb_set_all

`rgb_set_all(color, alpha = 1, layer = undefined)`

Paints every light of every device.

- `color` (Constant.Color)
- `alpha` (Real)
- `layer` (Struct.RgbLayer)

### rgb_set_type

`rgb_set_type(type, color, alpha = 1, layer = undefined)`

Paints every device of a type.

- `type` (String) "keyboard", "mouse", "mousemat", "headset", "keypad", ...
- `color` (Constant.Color)
- `alpha` (Real)
- `layer` (Struct.RgbLayer)

### rgb_set_device

`rgb_set_device(device, color, alpha = 1, layer = undefined)`

Paints a whole device.

- `device` (Struct.RgbDevice)
- `color` (Constant.Color)
- `alpha` (Real)
- `layer` (Struct.RgbLayer)

### rgb_set_zone

`rgb_set_zone(device, zone, color, alpha = 1, layer = undefined)`

Paints a zone of a device.

- `device` (Struct.RgbDevice)
- `zone` (Real, String) Its place in device.zones, or its name
- `color` (Constant.Color)
- `alpha` (Real)
- `layer` (Struct.RgbLayer)

Returns `Bool` false when the device hasn't got it

### rgb_set_led

`rgb_set_led(device, led, color, alpha = 1, layer = undefined)`

Paints one light of a device.

- `device` (Struct.RgbDevice)
- `led` (Real, String) From 0 to led_count - 1, or its name in led_names
- `color` (Constant.Color)
- `alpha` (Real)
- `layer` (Struct.RgbLayer)

Returns `Bool` false when the device hasn't got it

## RGB_effects

Every effect also takes the options layer, opacity, keys, types and device; see the guide.

### rgb_effect_bar

`rgb_effect_bar(keys, value = 1, options = {})`

A bar: health on the number row, ammunition on F1 to F12, progress on a light strip. The last light is dimmed to show parts. Set effect.value (0 to 1) when it changes. Options: color_full (c_lime), color_low (the colour it goes to as it empties; left out, it doesn't change), color_empty (the rest of the bar; left out, it shows what is below), and the common ones.

- `keys` (Array, String) In the order it fills; undefined for every light of the devices
- `value` (Real) 0 to 1
- `options` (Struct)

Returns `Struct.RgbEffect`

### rgb_effect_wave

`rgb_effect_wave(colors, options = {})`

Colours that travel across the devices, for a menu or a won level. Without an end. Options: waves_per_second (0.5; negative goes the other way), span (1: how many widths of a keyboard the colours take), angle (0: to the right, 90: up), and the common ones.

- `colors` (Array<Constant.Color>) They repeat, melting into each other
- `options` (Struct)

Returns `Struct.RgbEffect`

### rgb_effect_flash

`rgb_effect_flash(color, ms = 400, options = {})`

A flash that fades away: damage, a level up. Options: times (1: how many flashes in that time) and the common ones.

- `color` (Constant.Color)
- `ms` (Real) How long it lasts
- `options` (Struct)

Returns `Struct.RgbEffect`

### rgb_effect_pulse

`rgb_effect_pulse(color, options = {})`

Light that comes and goes like breathing: low health, a key to press. Without an end. Options: period (1500: milliseconds of one breath), color_other (the colour in between; left out, it shows what is below), and the common ones.

- `color` (Constant.Color)
- `options` (Struct)

Returns `Struct.RgbEffect`

### rgb_effect_ripple

`rgb_effect_ripple(key, color, options = {})`

A ring that runs out from a key: a hit, a key press. Options: ms (800: how long it lasts), reach (0.8: how far it gets, in keyboard widths), ring (0.12: how wide the ring is), and the common ones.

- `key` (String, Real) Where it starts; devices without that key start it in the middle
- `color` (Constant.Color)
- `options` (Struct)

Returns `Struct.RgbEffect`

### rgb_effect_cooldown

`rgb_effect_cooldown(keys, ms, options = {})`

A cooldown on the key of an ability: it starts dark, gets brighter as it recovers, and flashes when it is ready. Then the effect ends and the key shows what is below. With several keys they fill one after the other. Options: color_wait (c_red), color_ready (c_white), ready_ms (300: how long the flash takes), and the common ones.

- `keys` (Array, String, Real)
- `ms` (Real) How long the ability takes to recover
- `options` (Struct)

Returns `Struct.RgbEffect`

### rgb_effect_custom

`rgb_effect_custom(function, options = {})`

Your own effect. The function is called for every light of every frame with (seconds since it started, x, y, light, device): x goes from 0 (left) to 1 (right) and y down in the same unit. It returns a colour, [colour, alpha], or undefined to leave the light as it is. Options: ms (how long it lasts; left out, until it is stopped) and the common ones.

- `function` (Function)
- `options` (Struct)

Returns `Struct.RgbEffect`

### rgb_effect_stop

`rgb_effect_stop(effect)`

Stops an effect. Stopping it twice does nothing.

- `effect` (Struct.RgbEffect)

### rgb_effect_is_running

`rgb_effect_is_running(effect)`

Whether an effect is still going.

- `effect` (Struct.RgbEffect)

Returns `Bool`

## RGB_keys

The names of the keys.

### rgb_key_exists

`rgb_key_exists(key)`

Whether there is a key with that name, character or vk code.

- `key` (String, Real) Such as "w", "left_shift", "[" or vk_space

Returns `Bool`

### rgb_key_name

`rgb_key_name(key)`

The library's name of a key, for example "escape" for vk_escape.

- `key` (String, Real) A name, a character or a vk code

Returns `String` "" when there is no such key

### rgb_key_names

`rgb_key_names()`

The names of every key.

Returns `Array<String>`

### rgb_key_groups

`rgb_key_groups()`

The groups of keys that can be used where a key is asked for: "number_row" (1 to 0), "function_row", "wasd", "arrows", "letters", "numpad", "modifiers", and the ones you add with rgb_key_group_set.

Returns `Array<String>`

### rgb_key_group_set

`rgb_key_group_set(name, keys)`

Adds a group of keys, or replaces one: rgb_key_group_set("abilities", ["q", "e", "r", "f"]).

- `name` (String)
- `keys` (Array) Names or vk codes

## RGB_draw

The keyboard on screen.

### rgb_draw_keyboard

`rgb_draw_keyboard(device, x, y, width, names = true)`

Draws a US keyboard that shows the colours a device has now. Uses the current font for the names of the keys.

- `device` (Struct.RgbDevice) A keyboard: one of rgb_devices("keyboard"), or one made with rgb_virtual_add
- `x` (Real)
- `y` (Real)
- `width` (Real) The height is 0.2778 of it (6.25 / 22.5)
- `names` (Bool) Whether to write the names on the keys

### rgb_draw_keyboard_key_at

`rgb_draw_keyboard_key_at(x, y, width, at_x, at_y)`

The key of an rgb_draw_keyboard with the same place and size that is at a point, for example under the mouse.

- `x` (Real)
- `y` (Real)
- `width` (Real)
- `at_x` (Real)
- `at_y` (Real)

Returns `String` "" between keys
