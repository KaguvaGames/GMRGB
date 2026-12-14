# Checking GMRGB with real lights

Nothing here has been done yet: GMRGB was only tested with fake servers. It takes about ten minutes for each program. Use the demo, `source/GMRGB_gml/GMRGB.yyp`.

## OpenRGB (Windows, macOS or Linux)

1. Open OpenRGB. Give the keyboard an effect you recognise, such as a rainbow. In the **SDK Server** tab press **Start Server**.
2. Start the demo. The lights must **not** change.
3. Press **Use my real lights**. OpenRGB's dot turns green, your devices are listed, and the keyboard copies the one on screen.
4. Check that each key is the right one: W, A, S, D and the number row first, then Q, E, R and F.
5. Press H a few times: the number row empties and the keyboard flashes red.
6. Press **Give my lights back**. The effect of step 1 returns.
7. Take the lights again and **end the demo from the Task Manager**. The effect returns within a second or two.
8. Take them again and press Escape. The same.

If a device says "can't be set", it has no Direct mode; the guide explains `openrgb_modes`.

## Razer (Windows)

1. Open Razer Synapse, with the Chroma app. In Chroma's settings, apps must be allowed to control the lights.
2. Steps 2 to 8 above. "Razer Chroma" turns green instead. After step 7 Razer's own effect may take up to 15 seconds to return.
3. Check the mouse, the mat and the headset too, if you have them: GMRGB sends them colours without knowing whether they are there.

## Logitech (Windows)

Only if you accepted Logitech's licence and have the DLL (see the README).

1. Open G HUB and allow games to control the lighting.
2. In the demo's `rd_start`, add `logitech_dll: "C:\\full\\path\\LogitechLedEnginesWrapper.dll"`, and `backends: ["logitech"]` when `_real` is true.
3. Steps 2 to 8 above. In step 7, write down what happens: Logitech doesn't say what its lights do when a game dies.

## What to send back

The text under the list of devices, the name of the device, and which key was wrong, if any. Messages that start with `GMRGB:` in the output window help too.
