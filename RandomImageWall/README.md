# Random Image Wall (version 9)

Native Swift/AppKit application for macOS 10.15 and later, including the 2018 15-inch MacBook Pro.

## Build

Install Apple's command-line developer tools (`xcode-select --install`), open Terminal in this folder, and run:

```sh
./build-mac-app.sh
```

Then open `dist/Random Image Wall.app`. If opening an unsigned app is blocked, Control-click it in Finder and choose Open.

## Display and rating

Drop a folder containing images onto the app or use **Choose Folder**. The application uses **full-screen mode**; press **Escape** to return to the normal window. The window toolbar is hidden in full screen, but image overlay controls remain.

There are nine image slots: a 2 × 2 arrangement at left, one large center image, and a 2 × 2 arrangement at right. Images fill their regions with proportional enlargement and centered cropping. All eight side slots change independently at random **5–10-second intervals**. Images are drawn from a global shuffled deck that recycles after every eligible image is shown.

Click a side image to **star** it and hold for **40 seconds**. Further clicks on that position step backward through its history and restart the 40-second timer. When the timer expires, the history moves forward automatically at **2 seconds per image**, then returns to random selection.

As soon as stars exist, the large **center slot becomes a star-only gallery**. Its default change interval is **40 seconds**. The center has a discreet **‹ / speed / time / ›** overlay near its bottom edge. Use the arrows to navigate its star history or draw the next star. Move the speed slider **right for faster** changes or **left for slower** changes; the range is **5–120 seconds** and the readout shows the selected duration. The center image itself **cannot mark anything as a star**, even before stars exist.

All nine slots keep a **hollow white reject circle** in the upper-right corner. Clicking this marks the displayed image as a **dud**, immediately replaces it, and prevents it from reappearing. Rejecting a star removes it from the star-only center rotation. A dud designation takes precedence over a star.

## Move rejects into a subfolder

Exit full screen using **Escape**. Click **Move Rejects** in the window toolbar. Rated dud files currently found in the folder are moved into a newly created (or existing) `rejects/` subfolder. This is a move, **not a deletion**. When a destination filename already exists, the incoming file is renamed with a number rather than overwriting the existing one. The app reports any files it cannot move. Moving again is safe; already moved files are not moved twice.

`RandomImageWall-ratings.json` remains in the top-level folder, retaining the original image filenames and all star/dud ratings. The app does not search inside `rejects/`, so those images are excluded after reloading the folder too. The folder must be writable for ratings and file movement.

**Supported images:** JPG, JPEG, PNG, GIF, TIFF, BMP, HEIC, HEIF and WebP, according to codec support on your version of macOS. Only top-level files in the selected folder are scanned.

## Test reject movement

For a Foundation-only test that works on macOS or Linux:

```sh
swiftc Sources/RandomImageWall/RejectFileMover.swift Tests/RejectFileMoverSmoke.swift -o /tmp/reject-mover-smoke
/tmp/reject-mover-smoke
```