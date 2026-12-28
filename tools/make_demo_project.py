"""Writes the demo project's GameMaker resource files (.yyp / .yy) around the GML of scripts/ and objects/.

    python tools/make_demo_project.py [--template D:/Github/GMAsio/source/GMAsio_gml]

Run it after adding a script or an event. Only for the demo: games import the library (see README).
"""
import argparse, json, os, re, uuid

ap = argparse.ArgumentParser()
ap.add_argument("--template", default="D:/Github/GMAsio/source/GMAsio_gml")
T = ap.parse_args().template
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "source", "GMRGB_gml")
read = lambda p: open(p, encoding="utf-8").read()


def write(path, text):
    path = os.path.join(OUT, path)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f: f.write(text)


for name in ("linux", "mac", "main", "windows"):
    t = read(f"{T}/options/{name}/options_{name}.yy").replace("GMAsio", "GMRGB")
    t = re.sub(r'"option_gameguid":"[^"]*"', '"option_gameguid":"%s"' % uuid.uuid5(uuid.NAMESPACE_DNS, "GMRGB"), t)
    write(f"options/{name}/options_{name}.yy", t)

SCRIPTS = {"RGB": "GMRGB", "RGB_keys": "GMRGB", "RGB_effects": "GMRGB", "RGB_draw": "GMRGB", "RGB_openrgb": "GMRGB", "RGB_chroma": "GMRGB", "RGB_logitech": "GMRGB",
           "scr_rgb_demo": "Demo/Scripts", "scr_rgb_autotest": "Demo/Scripts", "scr_rgb_fakes": "Demo/Scripts", "scr_rgb_golden": "Demo/Scripts"}
for name, folder in SCRIPTS.items():
    write(f"scripts/{name}/{name}.yy", """{
  "$GMScript":"v1",
  "%%Name":"%s",
  "isCompatibility":false,
  "isDnD":false,
  "name":"%s",
  "parent":{
    "name":"%s",
    "path":"folders/%s.yy",
  },
  "resourceType":"GMScript",
  "resourceVersion":"2.0",
}""" % (name, name, folder.split("/")[-1], folder))

EVENTS = {"Create_0": (0, 0), "Step_0": (3, 0), "Draw_64": (8, 64), "Other_3": (7, 3), "Other_68": (7, 68)}
OBJECTS = {"obj_gmrgb": "GMRGB", "obj_rgb_demo": "Demo/Objects"}
OBJ = read(f"{T}/objects/obj_asio_app/obj_asio_app.yy")
for name, folder in OBJECTS.items():
    evs = [f[:-4] for f in sorted(os.listdir(os.path.join(OUT, "objects", name))) if f.endswith(".gml")]
    lines = "".join('    {"$GMEvent":"v1","%%Name":"","collisionObjectId":null,"eventNum":%d,"eventType":%d,"isDnD":false,"name":"","resourceType":"GMEvent","resourceVersion":"2.0",},\n'
                    % (EVENTS[e][1], EVENTS[e][0]) for e in evs)
    t = re.sub(r'"eventList":\[.*?\n  \],', lambda m: '"eventList":[\n' + lines + "  ],", OBJ, flags=re.S).replace("obj_asio_app", name)
    t = t.replace('"name":"Objects",\n    "path":"folders/Demo/Objects.yy"', '"name":"%s",\n    "path":"folders/%s.yy"' % (folder.split("/")[-1], folder))
    if name == "obj_gmrgb": t = t.replace('"visible":true', '"visible":false')
    write(f"objects/{name}/{name}.yy", t)

room = read(f"{T}/rooms/rm_asio_menu/rm_asio_menu.yy")
inst = re.search(r'^ +\{"\$GMRInstance".*$', room, flags=re.M).group(0).replace("inst_ASIO_MENU_0", "inst_RGB_DEMO").replace("obj_asio_app", "obj_rgb_demo")
room = re.sub(r'"instanceCreationOrder":\[.*?\n  \],', '"instanceCreationOrder":[\n    {"name":"inst_RGB_DEMO","path":"rooms/rm_rgb_demo/rm_rgb_demo.yy",},\n  ],', room, flags=re.S)
room = re.sub(r'"instances":\[\n.*?\n      \]', lambda m: '"instances":[\n' + inst + "\n      ]", room, flags=re.S)
write("rooms/rm_rgb_demo/rm_rgb_demo.yy", room.replace("rm_asio_menu", "rm_rgb_demo"))

t = read(f"{T}/GMAsio.yyp")
t = t.replace('"%Name":"GMAsio",\n  "AudioGroups"', '"%Name":"GMRGB",\n  "AudioGroups"').replace('"name":"GMAsio",\n  "resources"', '"name":"GMRGB",\n  "resources"')
t = t.replace('"%Name":"GMAsio","folderPath":"folders/GMAsio.yy","name":"GMAsio"', '"%Name":"GMRGB","folderPath":"folders/GMRGB.yy","name":"GMRGB"')
res = lambda n, kind: '    {"id":{"name":"%s","path":"%s/%s/%s.yy",},},\n' % (n, kind, n, n)
ours = [res("ExtensionCore", "extensions"), res("GMRGB", "extensions")] + [res(n, "scripts") for n in ["ExtensionCore_api", "ExtensionCore_exports", "GMRGB_API", *SCRIPTS]]
ours += [res(n, "objects") for n in OBJECTS] + [res("rm_rgb_demo", "rooms")]
t = re.sub(r'  "resources":\[\n.*?\n  \],', lambda m: '  "resources":[\n' + "".join(ours) + "  ],", t, flags=re.S)
t = re.sub(r'"RoomOrderNodes":\[.*?\n  \],', '"RoomOrderNodes":[\n    {"roomId":{"name":"rm_rgb_demo","path":"rooms/rm_rgb_demo/rm_rgb_demo.yy",},},\n  ],', t, flags=re.S)
inc = '"IncludedFiles":[\n    {"$GMIncludedFile":"","%Name":"notosans_bold.ttf","CopyToMask":-1,"filePath":"datafiles","name":"notosans_bold.ttf","resourceType":"GMIncludedFile","resourceVersion":"2.0",},\n    {"$GMIncludedFile":"","%Name":"notosans_bold_ofl.txt","CopyToMask":-1,"filePath":"datafiles","name":"notosans_bold_ofl.txt","resourceType":"GMIncludedFile","resourceVersion":"2.0",},\n  ],'
t = re.sub(r'"IncludedFiles":\[.*?\],', lambda m: inc, t, count=1, flags=re.S)
assert "asio" not in t.lower(), re.findall(r".*asio.*", t, flags=re.I)[:5]
write("GMRGB.yyp", t)

# every .yy must parse once its trailing commas are gone, and every resource must exist
for root, _, files in os.walk(OUT):
    if os.sep + "source" + os.sep in root[len(OUT):]: continue
    for f in files:
        if f.endswith((".yy", ".yyp")): json.loads(re.sub(r",(\s*[}\]])", r"\1", read(os.path.join(root, f))))
for path in re.findall(r'"id":\{"name":"[^"]*","path":"([^"]*)"', t): assert os.path.exists(os.path.join(OUT, path)), path
print("ok:", len(SCRIPTS), "scripts,", len(OBJECTS), "objects")
