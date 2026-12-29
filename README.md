# Casual Image Sort

Two separate native macOS applications for browsing and curating image folders.

## Random Image Wall

Nine-image display: four small images on each side and one large center image. The side images change independently every **5–10 seconds**. Clicking a picture holds it for **40 seconds** and selects it as a **star**; subsequent clicks rewind the history in that position, with the last selected picture retained. Forward playback uses **2-second** steps. The **hollow, white-outlined circle in the upper-right corner** of each image marks it as a **dud**, immediately replaces it, and prevents it from reappearing. Once any stars exist, the center position plays only stars, each for 40 seconds.

Ratings are stored alongside the images in `RandomImageWall-ratings.json`. Duds take precedence over stars.

## Star Wall

A separate three-across slideshow that reads the same ratings file and displays **only stars**. Each position changes independently after a random **5–30 seconds**. It does not modify ratings.

## Shared behavior

- Drop a folder onto the window to start.
- Full-screen mode uses the whole display and hides window controls; press **Escape** to leave.
- Images fill their regions proportionally, cropping as necessary rather than stretching.
- Designed for macOS, including the 2018 15-inch MacBook Pro.

## Source and builds

The initial Swift source distributions were provided as `Casual-Image-Sort-both-apps-v8.zip` and `StarWall-source.zip` in the development conversation. Each contains a `Package.swift`, `Sources/.../main.swift`, and `build-mac-app.sh`. Build on a Mac with Apple's Swift toolchain by running `./build-mac-app.sh`; the resulting application is under `dist/`.

**Repository status:** This README documents both applications. The source archives still need to be committed into the respective application directories. Do not mistake this documentation for an installable release. Native compilation has not been verified.
