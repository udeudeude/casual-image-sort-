# Casual Image Sort

Two native macOS Swift applications sharing the same folder-based ratings.

## Random Image Wall (v9)

Nine positions: four small images at left, one large center image, and four small images at right. Side images change independently every **5–10 seconds**. Click a side image to mark it as a **star** and hold it **40 seconds**; further clicks rewind that position's history. Afterward it plays back through history every **2 seconds** before resuming random images.

Once stars exist, the **center shows only stars**, normally for **40 seconds each**. Its small bottom overlay has **back**, **forward**, and a **speed slider** (5–120 seconds, right is faster). The center never nominates stars; it retains its hollow reject circle in the top-right corner.

The hollow circle on any tile marks that image as a **dud**, immediately skipping it everywhere. The app records stars and duds in `RandomImageWall-ratings.json` in the selected image folder.

In **windowed mode**, the **Move Rejects** button moves all rated dud images found in the chosen folder to a `rejects/` subfolder. It never overwrites existing files: a filename collision results in a numbered alternative. The ratings file stays in place and continues to record original names. Images in `rejects/` are not scanned on subsequent launches. The Move Rejects button is hidden in full-screen mode; press **Escape** to reveal it.

## Star Wall

Three images side by side, each changing independently every **5–30 seconds**. Shows only stars from the same ratings file and excludes duds. It does not modify ratings or move files.

## Build on macOS

Open Terminal, navigate to either application folder, and run:

```sh
chmod +x build-mac-app.sh
./build-mac-app.sh
```

Open `dist/Random Image Wall.app` or `dist/Star Wall.app`. Drop your image folder onto the window. Full screen hides the window toolbar; **Escape** exits full screen. Images fill their regions without distortion (they may be cropped).

These are source distributions, not signed or notarized applications. Full macOS graphical testing must be done on a Mac. The separate reject file mover has an automated smoke test under `RandomImageWall/Tests`.