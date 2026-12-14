"""Writes scripts/scr_rgb_golden: the bytes that the autotest expects, and the ones its fake servers answer with.

    python tools/make_golden.py

Everything here is written from the protocols' documents (OpenRGB's OpenRGBSDK.md, Razer's Chroma SDK REST pages), apart from the
library and without looking at its code's results, so that a misreading has to happen twice to go unnoticed.
"""
import json, os, struct

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "source", "GMRGB_gml", "scripts", "scr_rgb_golden", "scr_rgb_golden.gml")
u16 = lambda v: struct.pack("<H", v)
u32 = lambda v: struct.pack("<I", v)
i32 = lambda v: struct.pack("<i", v)
text = lambda s: u16(len(s.encode()) + 1) + s.encode() + b"\0"
rgb = lambda r, g, b: r | g << 8 | b << 16
packet = lambda dev, pid, data=b"": b"ORGB" + u32(dev) + u32(pid) + u32(len(data)) + data
sized = lambda data: u32(len(data) + 4) + data  # data_size counts itself


# --- OpenRGB: "Mode Data", "Zone Data", "LED Data", "Controller Data" ---
def mode(m, p):
    name, value, flags, color_mode, colors = m
    b = text(name)
    if p < 6: b += i32(value)
    b += u32(flags) + u32(1) + u32(9)                  # speed_min, speed_max
    if p >= 3: b += u32(0) + u32(100)                  # brightness_min, brightness_max
    b += u32(0) + u32(len(colors)) + u32(5)            # colors_min, colors_max, speed
    if p >= 3: b += u32(75)                            # brightness
    b += u32(1) + u32(color_mode) + u16(len(colors))   # direction, color_mode
    return b + b"".join(u32(c) for c in colors)


def zone(z, p):
    name, ztype, count, matrix, segments = z
    b = text(name) + i32(ztype) + u32(count) * 3       # leds_min, leds_max, leds_count
    if matrix:
        h, w, cells = matrix
        b += u16(8 + 4 * len(cells)) + u32(h) + u32(w) + b"".join(u32(0xFFFFFFFF if c is None else c) for c in cells)
    else:
        b += u16(0)
    if p >= 4:
        b += u16(len(segments))
        for sname, stype, start, n in segments:
            b += text(sname) + i32(stype) + u32(start) + u32(n)
            if p >= 6: b += u16(0) + u32(0)            # matrix_map, flags
    if p >= 5: b += u32(0)                             # zone flags
    if p >= 6: b += i32(-1) + u16(0) + text("")        # active_mode, modes, display name
    return b


def controller(d, p):
    b = i32(d["type"]) + text(d["name"])
    if p >= 1: b += text("Fake")
    b += text("Made for a test") + text("1.2.3") + text(d["serial"]) + text("HID: nowhere")
    b += u16(len(d["modes"]))
    mode_at = len(b) + 4
    b += i32(d["active"]) + b"".join(mode(m, p) for m in d["modes"])
    b += u16(len(d["zones"])) + b"".join(zone(z, p) for z in d["zones"])
    b += u16(len(d["leds"]))
    for i, n in enumerate(d["leds"]): b += text(n) + (u32(1000 + i) if p < 6 else b"")
    b += u16(len(d["colors"]))
    colors_at = len(b) + 4
    b += b"".join(u32(c) for c in d["colors"])
    if p >= 5: b += u16(0) + u32(1)                    # other LED names, flags
    if p >= 6: b += text("") + u32(3) + b"{}\0"        # display name, configuration
    return sized(b), mode_at, colors_at


_ = None
KEYBOARD = dict(type=5, name="Fake Keyboard", serial="KB-1", active=1,
    modes=[("Direct", 0xFFFF, 1 << 5, 1, []), ("Breathing", 3, 1 | 1 << 4 | 1 << 6, 2, [rgb(255, 0, 0), rgb(0, 128, 255)])],
    zones=[("Keyboard", 2, 12, (3, 5, [0, 1, 2, 3, 4, _, 5, _, 11, 10, 6, 7, 8, 9, _]), []), ("Logo", 0, 1, None, [])],
    leds=["Key: Escape", "Key: 1", "Key: 2", "Key: 3", "Key: 4", "Key: W", "Key: A", "Key: S", "Key: D", "Key: \\ (ANSI)", "Key: Number Pad 7", "Key: Ñ", "Logo"],
    colors=[rgb(i, 2 * i, 255 - i) for i in range(13)])
MOUSE = dict(type=6, name="Fake Mouse", serial="", active=0,
    modes=[("Static", 1, 1 << 6, 2, [rgb(9, 9, 9)])], zones=[("Wheel", 0, 1, None, [])], leds=["Wheel"], colors=[rgb(9, 9, 9)])
STRIP = dict(type=4, name="Fake Strip", serial="LS-9", active=0,
    modes=[("Direct", 0, 1 << 5, 1, [])], zones=[("Left", 1, 2, None, []), ("Right", 1, 3, None, [("Inner", 1, 0, 2), ("Outer", 1, 2, 1)])],
    leds=["LED 1", "LED 2", "LED 3", "LED 4", "LED 5"], colors=[rgb(10 * i, 0, 0) for i in range(5)])
DEVICES = [KEYBOARD, MOUSE, STRIP]
IDS = [11, 22, 33]  # version 6 gives ids of its own

leds = lambda dev, colors: packet(dev, 1050, sized(u16(len(colors)) + b"".join(u32(c) for c in colors)))
use_mode = lambda dev, d, i, p: packet(dev, 1101, sized(i32(i) + mode(d["modes"][i], p)))


def per_protocol(p):
    dev = IDS if p >= 6 else [0, 1, 2]
    k, s = dev[0], dev[2]
    ask = (lambda d: packet(d, 1)) if p == 0 else (lambda d: packet(d, 1, u32(p)))
    red_w = [0] * 13; red_w[5] = rgb(255, 0, 0)        # "w" painted red
    wasd = [0] * 13
    for i in (5, 6, 7, 8): wasd[i] = rgb(0, 255, 255)
    right = [0, 0, rgb(1, 2, 3), rgb(1, 2, 3), rgb(1, 2, 3)]
    keyboard_back = leds(k, KEYBOARD["colors"]) + use_mode(k, KEYBOARD, 1, p)                        # an effect: its colours, then its mode
    strip_back = leds(s, STRIP["colors"]) + use_mode(s, STRIP, 0, p) + leds(s, STRIP["colors"])      # Direct: the colours again
    data = [controller(d, p) for d in DEVICES]
    return dict(
        ids=dev, devices=[dict(hex=b.hex(), mode_at=m, colors_at=c, count=len(d["leds"])) for (b, m, c), d in zip(data, DEVICES)],
        count=(u32(3) + (b"".join(u32(i) for i in IDS) if p >= 6 else b"")).hex(),
        hello=(packet(0, 40, u32(p)) + packet(0, 50, b"GMRGB autotest\0")).hex(),
        ask_list=(packet(0, 0) + b"".join(ask(d) for d in dev)).hex(),
        take_keyboard=(ask(k) + use_mode(k, KEYBOARD, 0, p)).hex(), red_w=leds(k, red_w).hex(), wasd=leds(k, wasd).hex(), keyboard_back=keyboard_back.hex(),
        take_strip=(ask(s) + use_mode(s, STRIP, 0, p)).hex(), strip_right=leds(s, right).hex(), strip_back=strip_back.hex(),
        guard=((packet(0, 40, u32(p)) if p > 0 else b"") + keyboard_back + strip_back).hex())


# --- Razer Chroma: the bodies of the REST calls ---
dump = lambda o: json.dumps(o, separators=(",", ":"), ensure_ascii=False)
def keyboard(cells, logo=0):
    color, key = [[0] * 22 for _ in range(6)], [[0] * 22 for _ in range(6)]
    for (r, c), v in cells.items(): color[r][c] = v
    for r, c in ALL_KEYS: key[r][c] = 0x01000000 | color[r][c]
    color[0][20] = logo
    return dump({"effect": "CHROMA_CUSTOM_KEY", "param": {"color": color, "key": key}})

# RZKEY: row and column of every key of Razer's list that GMRGB knows ("Keyboard" page of the documents)
ROWS = {0: [1] + list(range(3, 18)), 1: list(range(0, 22)), 2: list(range(0, 22)), 3: list(range(0, 13)) + [13, 14, 18, 19, 20],
        4: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 14, 16, 18, 19, 20, 21], 5: [0, 1, 2, 3, 7, 11, 12, 13, 14, 15, 16, 17, 19, 20]}
ALL_KEYS = [(r, c) for r, cs in ROWS.items() for c in cs]
grid = lambda rows, cols, cells={}: [[cells.get((r, c), 0) for c in range(cols)] for r in range(rows)]
CHROMA = dict(
    open=dump({"title": "GMRGB autotest", "description": "A \"test\" with ñ", "author": {"name": "GMRGB", "contact": "none"},
               "device_supported": ["keyboard", "mouse", "headset", "mousepad", "keypad", "chromalink"], "category": "game"}),
    red_w=keyboard({(2, 3): rgb(255, 0, 0)}),
    wasd_logo=keyboard({(2, 3): rgb(1, 2, 3), (3, 2): rgb(1, 2, 3), (3, 3): rgb(1, 2, 3), (3, 4): rgb(1, 2, 3)}, rgb(255, 255, 255)),
    none=dump({"effect": "CHROMA_NONE"}),
    mouse_logo=dump({"effect": "CHROMA_CUSTOM2", "param": grid(9, 7, {(7, 3): rgb(0, 0, 255)})}),
    mousepad=dump({"effect": "CHROMA_CUSTOM", "param": [rgb(0, 0, 255)] * 20}),
    headset=dump({"effect": "CHROMA_CUSTOM", "param": [rgb(0, 0, 255)] * 5}),
    keypad=dump({"effect": "CHROMA_CUSTOM", "param": [[rgb(0, 0, 255)] * 5] * 4}),
    chromalink=dump({"effect": "CHROMA_CUSTOM", "param": [rgb(0, 0, 255)] * 5}))


def gml(v):
    if isinstance(v, dict): return "{ " + ", ".join(f"{k}: {gml(x)}" for k, x in v.items()) + " }"
    if isinstance(v, (list, tuple)): return "[" + ", ".join(gml(x) for x in v) + "]"
    if isinstance(v, str): return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    return str(v)


os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write("// Written by tools/make_golden.py from the protocols' documents. Don't edit it\n\n")
    f.write("/// OpenRGB, for each protocol version: what the fake server answers and the packets the library must send, in hexadecimal\n")
    f.write("function rgb_golden_openrgb()\n{\n    return [\n" + "".join(f"        {gml(per_protocol(p))},\n" for p in range(7)) + "    ];\n}\n\n")
    f.write("/// Razer Chroma: the bodies of the requests\nfunction rgb_golden_chroma()\n{\n    return " + gml(CHROMA) + ";\n}\n")
print("ok:", os.path.normpath(OUT), os.path.getsize(OUT))
