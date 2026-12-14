# GMRGB guide

## Painting

Paint stays until you clear it or paint over it. There is nothing to call every step.

```gml
rgb_set_all(#0B1430);                        // every light of every device
rgb_set_type("mouse", c_white);              // every mouse
rgb_set_keys("wasd", c_aqua);                // a group
rgb_set_keys(["q", "e", vk_space], #FFB020); // names and vk_ codes can be mixed
rgb_set_key("escape", c_red);
rgb_clear_keys("escape");                    // what is below shows again
```

On one layer the most specific paint wins, whatever the order: a single light, then a key, a zone, a device, a type, everything.

**Keys** are named in lower case: `"w"`, `"1"`, `"f5"`, `"left_shift"`, `"numpad_7"`, `"up"`, `"page_up"`. The character (`"["`), a `vk_` code and `ord("W")`
work too. `rgb_key_names()` gives them all. Groups: `number_row` (1 to 0), `function_row`, `wasd`, `arrows`, `letters`, `numpad`, `modifiers`.
Add your own with `rgb_key_group_set("abilities", ["q", "e", "r"])`, for example after the player changes the controls.

A hexadecimal colour right after `[` needs a space: `[ #FF0000, ...]`. GameMaker reads `[#` as the start of something else.

## Effects

Each function starts an effect and returns it. Its fields can be changed while it runs.

| | Ends | For example |
|---|---|---|
| `rgb_effect_bar(keys, value, options)` | no | health: set `effect.value` |
| `rgb_effect_cooldown(keys, ms, options)` | yes | an ability that recovers, with a flash when it is ready |
| `rgb_effect_flash(color, ms, options)` | yes | damage, a level up |
| `rgb_effect_ripple(key, color, options)` | yes | a ring that runs out from a key |
| `rgb_effect_pulse(color, options)` | no | low health, "press this key" |
| `rgb_effect_wave(colors, options)` | no | menus, victory |
| `rgb_effect_custom(function, options)` | if you give `ms` | anything else |

Options for all of them: `layer`, `opacity`, and where it shows: `keys`, `types` (`["mouse", "headset"]`) and `device`. The options of each one are in [API.md](API.md).

`rgb_effect_stop(effect)` ends one; `rgb_layer_clear(layer)` ends all those of a layer.

Your own effect is a function that is asked for the colour of every light:

```gml
rgb_effect_custom(function(_seconds, _x, _y, _led, _device)
{
    // _x goes from 0 at the left to 1 at the right; _y goes down, in the same unit
    return merge_color(c_black, c_orange, 0.5 + 0.5 * sin(_seconds * 3 + _x * 10));
}, { opacity: 0.8 });
```

It may return a colour, `[colour, alpha]`, or `undefined` to leave the light as it is.

## Layers

Without layers, a flash would have to remember what was under it. Give each part of the game its own:

```gml
abilities = rgb_layer_create(10);                     // the priority: higher covers lower
alerts = rgb_layer_create(20);
menu = rgb_layer_create(30);

rgb_effect_cooldown("q", 3000, { layer: abilities });
rgb_effect_flash(c_red, 400, { layer: alerts });

rgb_effect_wave([c_red, c_yellow, c_aqua], { layer: menu }); // the menu opens
rgb_layer_clear(menu);                                       // and closes: the game is back
```

Everything without a layer goes to the first one, with priority 0. A layer has `visible`, `opacity` and `blend`: `RgbBlend.Normal`, `Add`, `Multiply`
(for example to dim everything but the keys in use) and `Max`.

## An options screen

Give the player a switch and a brightness:

```gml
if (lights_on) rgb_start({ name: "My Game" }); else rgb_stop();
rgb_set_brightness(0.6);
```

What is painted is kept between `rgb_stop` and `rgb_start`.

`rgb_backend_state("openrgb")` says `"searching"`, `"connecting"`, `"ready"` or `"off"`, which is enough for a line such as "Open OpenRGB and start its SDK server".
`rgb_draw_keyboard(device, x, y, width)` shows a keyboard. `rgb_virtual_add()` makes one that
needs no hardware. Its colours only change while the library runs; `rgb_start({ backends: [] })` runs it without looking for real lights.

Many players like the lights back when they switch to another window:

```gml
// Step
if (window_has_focus()) rgb_resume(); else rgb_pause();
```

## Devices

`rgb_devices()` lists them, and `rgb_devices("keyboard")` only one type. Each is a struct to read: `name`, `type`, `vendor`, `backend`, `controllable`, `led_count`, `led_names`, `zones`, `active`.

```gml
var _list = rgb_devices("ledstrip");
for (var i = 0; i < array_length(_list); i++) rgb_effect_bar(undefined, 0.5, { device: _list[i] });
```

Types: `keyboard`, `mouse`, `mousemat`, `headset`, `headset_stand`, `keypad`, `light`, `ledstrip`, `motherboard`, `ram`, `gpu`, `cooler`, `case`, `gamepad`, `speaker`, `monitor`,
`laptop`, `microphone`, `accessory`, `storage`, `virtual_device`, `unknown`.

The list changes while the game runs. Ask for it again when `on_event` says `RgbEvent.DevicesChanged`, rather than keeping it.

If the player's program offers one keyboard both through OpenRGB and Razer, both will set its colours, to the same ones. Use `backends` to choose one.

## Options of `rgb_start`

| Option | Default | |
|---|---|---|
| `name`, `description`, `author`, `contact` | the game's name | Shown by the lighting programs |
| `backends` | `["openrgb"]`, and `"chroma"` on Windows | Add `"logitech"`, or leave some out. `[]` uses no real lights |
| `fps` | 30 | The most frames sent per second. Nothing is sent when nothing changes |
| `brightness` | 1 | |
| `retry_seconds` | 10 | Between two tries to find a program |
| `release_ms` | 500 | How long a device is kept after the last thing painted on it went away |
| `guard` | `true` | The helper process that gives the lights back if the game crashes |
| `on_event` | none | `function(type, backend, message)`, with `RgbEvent` as type |
| `openrgb_host`, `openrgb_port` | `"127.0.0.1"`, 6742 | OpenRGB can run on another computer |
| `openrgb_protocol` | 5 | The newest version of the protocol to use, up to 6. Older versions of OpenRGB get the one they know |
| `openrgb_modes` | `["Direct"]` | See below |
| `chroma_host`, `chroma_port` | `"127.0.0.1"`, 54235 | |
| `logitech_dll` | none | The full path of Logitech's DLL. Giving it turns that backend on |

**`openrgb_modes`**: OpenRGB calls "Direct" the mode made for colours that change all the time. Some devices only have "Custom" or "Static", and in some of them
each change is written to a memory that stands a limited number of writes. With an animation at 30 a second, 100,000 writes take one hour. If you add those modes, use still
colours and a low `fps`, and let the player choose.

## How fast it is

Every frame works out the colours of each device in GML: about a hundred lights times the layers with something on them. On a slow computer use `fps: 20`.
A custom effect runs its function once per light.
