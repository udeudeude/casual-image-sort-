# Star Wall

A separate native macOS app for displaying only images marked as stars by Random Image Wall version 6 or later.

## Build

On macOS 10.15 or later with Apple's Swift developer tools installed:

```sh
./build-mac-app.sh
```

Open `dist/Star Wall.app`.

## Use

Drag an image folder onto the window, or click Choose Folder. The folder must contain `RandomImageWall-ratings.json`, written by Random Image Wall. The app reads its `stars` and `duds` filename arrays and displays only stars not marked as duds. It does not change the ratings file.

Three images appear side by side, enlarged to fill their slots without stretching; some cropping is expected. Each independently changes at a randomly chosen interval of 5 to 30 seconds. Images are shuffled in cycles and continue indefinitely. A folder with fewer than three stars necessarily repeats images in multiple slots.

Use Full Screen to fill the display and Escape to return to windowed mode. The controls disappear in full screen.

The folder is read on selection; select it again to refresh after ratings change in the other app.