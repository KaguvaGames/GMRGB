# GMRGB

Your game's state on the player's RGB keyboard, mouse and other lights: health on the number row, cooldowns on the ability
keys, a red flash when hit. One set of GameMaker functions for **OpenRGB** (many brands), **Razer Chroma** and **Logitech**,
on Windows, macOS and Linux. The lights are always given back, also when the game crashes.

```gml
// Create, once
rgb_start({ name: "My Game" });
rgb_set_all(#0B1430);
rgb_set_keys("wasd", c_aqua);
health_bar = rgb_effect_bar("number_row", 1, { color_full: c_lime, color_low: c_red });

// Step
health_bar.value = hp / hp_max;

// When things happen
rgb_effect_flash(c_red, 400);                 // hit
rgb_effect_cooldown("q", 3000);               // ability used
```

Nothing else is needed: the library finds the devices, also when the player opens their lighting program later, and stops by
itself at the end of the game. With no lights at all, every function still works and does nothing visible.

- [docs/GUIDE.md](docs/GUIDE.md): layers, effects, devices, options, an options screen
- [docs/API.md](docs/API.md): every function
- [docs/HARDWARE_TEST.md](docs/HARDWARE_TEST.md): how to check it with real lights

## When to use it

**A good choice for:**

- Health, cooldowns and hits shown on the player's RGB keyboard, mouse and other lights.
- Many brands through the free OpenRGB program, on Windows, Mac and Linux, with the player's lights given back afterwards.

**Better with something else:**

- Information every player needs: draw it on the screen, because most lights need another program running on the computer.
- The light on a game controller: GMSDLGamepad sets it, with no lighting program.
- Games you sell with Razer lights on: read Razer's terms first. We tested with pretend servers only, never with real lights.

## Install

Import from `source/GMRGB_gml`: the extensions `ExtensionCore` and `GMRGB`, the scripts `ExtensionCore_api`, `ExtensionCore_exports`,
`GMRGB_API` and everything in the folder `GMRGB` (`RGB`, `RGB_keys`, `RGB_effects`, `RGB_draw`, `RGB_openrgb`, `RGB_chroma`, `RGB_logitech`),
and the object `obj_gmrgb`. The library makes that object by itself; don't put it in a room.

## What the player needs, and what you may ship

| | The player needs | You ship | Systems | On by default |
|---|---|---|---|---|
| **OpenRGB** | [OpenRGB](https://openrgb.org) running, with its **SDK Server** started | nothing | Windows, macOS, Linux | yes |
| **Razer Chroma** | Razer's program (Synapse with the Chroma app) | nothing | Windows | yes, on Windows |
| **Logitech** | Logitech G HUB, with games allowed to set the lights | Logitech's DLL, under Logitech's licence | Windows | **no** |

**OpenRGB** is free software (GPL-2.0). GMRGB talks to it over a network connection and contains none of its code, so your game
takes on none of its licence.

**Razer Chroma**: GMRGB calls the REST service that Razer's program runs on the player's computer. No file of Razer's is
included or needed. But Razer's [API terms of use](https://www.razer.com/legal/razer-api-terms-of-use) say that using a Razer API means
accepting them, limit commercial use of the material they license, and ask for attribution. Whether they cover this service is for
you to judge **before you sell a game with it on**. To leave it out: `rgb_start({ backends: ["openrgb"] })`.

**Logitech** works through a DLL whose licence lets you use it but gives no right to pass it on. So GMRGB doesn't include it, and the
backend stays off until you bring the file:

1. Get the LED Illumination SDK from [Logitech's developer page](https://www.logitechg.com/en-us/innovation/developer-lab.html), and read and accept its licence. Ask Logitech if you want to ship the DLL with a game.
2. Give its full path (64-bit version):
   `rgb_start({ logitech_dll: program_directory + "\\LogitechLedEnginesWrapper.dll" })`

## How the lights are given back

| | While it runs | The game ends | The game crashes or is killed |
|---|---|---|---|
| OpenRGB | Before the first colour, GMRGB reads the device's colours and mode | Both are sent back | A small helper process sends them |
| Razer | Opens a session only while something is painted | The session is closed | The helper closes it; without it, Razer's service does after 15 seconds |
| Logitech | Logitech's SDK saves the lighting when it starts | The SDK restores it | Up to G HUB. Logitech doesn't document it and **it is not tested** |

A device is taken only when something is painted on it, and given back half a second after nothing is left. The helper is
`gmrgb_guard.exe` on Windows (next to `GMRGB.dll`) and a child process of the game on macOS and Linux. It starts with the first light and
ends with the game. It can't help when the computer loses power, or when someone ends it together with the game.

## Limits

- **OpenRGB devices without a "Direct" mode are listed but left alone.** Their other modes may store every colour in a memory that wears
  out. `openrgb_modes` in `rgb_start` lets you include them; read the guide first.
- Razer's service can't say which devices are plugged in, so GMRGB lists the six kinds it knows.
- Logitech: keyboards with a light in each key, and "everything else" with one colour. Its SDK offers no list of devices.
- On a keyboard with another layout, keys are named by their US place. A key that only exists there can be painted through its light's name.
- If your game has its own **Async - Networking** event, GMRGB's connections appear there too, like any other socket of the game.
  Compare `async_load[? "id"]` with your own sockets, as GameMaker's manual recommends.
- Not for HTML5, phones or consoles.

## What has been tested

On 2026-12-12, with fake servers, never with real lights or the real programs:

| | Windows 10 | macOS (Apple silicon) | Ubuntu 24.04 (VM) |
|---|---|---|---|
| Autotest in the game | 472 passed, 0 failed | 454 passed, 0 failed | 454 passed, 0 failed |
| The helper process, 6 ways of ending | 19 of 19 | 19 of 19 | 19 of 19 |
| A game killed while it lights a fake OpenRGB server | given back | given back | given back |
| A game that ends in the usual way | given back | given back | given back |

- **OpenRGB**, versions 0 to 6 of its protocol: every byte sent is compared with a reference written separately, in Python, from OpenRGB's
  document. The reference was also read and written again by OpenRGB's own code: the same bytes, except the value of one flag in version 5 that GMRGB ignores.
- **Razer**: every request and body is compared with a reference written from Razer's REST pages. The fake service is ours.
- **Logitech**: the calls are checked on Windows with a DLL of our own that has the same functions.
- **Not tested**: any real keyboard, OpenRGB itself, Razer's program, Logitech's DLL and G HUB.

Run it yourself: set `GMRGB_AUTOTEST=1` and start the demo, or use `tools/windows/run_windows.ps1`, `tools/mac/run_mac.sh` or `tools/linux`.
It uses ports of its own and never reaches a real lighting program. The 18 checks more on Windows are Logitech's.

## The demo

`source/GMRGB_gml/GMRGB.yyp`. A keyboard on screen shows the lights of a small pretend game: hits, healing, four abilities, a
menu wave. It touches no real light until **Use my real lights** is pressed.

## For the maintainer

| | |
|---|---|
| `source/GMRGB_gml/scripts/RGB*` | the library, in GML |
| `source/GMRGB_gml/extensions/GMRGB/source` | the native part: the helper process and the calls to Logitech's DLL. Edit `spec.gmidl` and `src/`; `tools/extgen.sh` writes the rest, then run `tools/sync_yy.py` |
| `tools/make_golden.py` | writes the reference bytes of the autotest |
| `tools/make_demo_project.py`, `tools/make_api_docs.py` | write the project's `.yy` files and `docs/API.md` |
| `tests/native` | the helper's test, a fake OpenRGB server in C++ and a fake Logitech DLL |

OpenRGB and Chroma are GML because both are small text or binary protocols over TCP: one version for three systems, with nothing to build. What GML
can't do is outlive the game or call a DLL that may not be there, and that is all the native part does.

The demo's font is Noto Sans Bold, Copyright 2015 Google LLC, under the [SIL Open Font License 1.1](source/GMRGB_gml/datafiles/notosans_bold_ofl.txt).
OpenRGB, Razer, Chroma, Logitech and G HUB are names of their owners, who have nothing to do with GMRGB.

## Support

GMRGB is free, also in games that you sell (see the licence). If it helps your game, you can support Kaguva Games
on Ko-fi: https://ko-fi.com/kaguva. Tips pay for new extensions and test devices. They are never required.

## Licence

GMRGB: free to use, also in games you sell. Your game's credits must say "Uses GMRGB by Kaguva Games". See [LICENSE](LICENSE).
