# Spin

Spin is an iPhone app that turns your own photos into a rotating wall of glossy covers, styled like a vinyl crate. It is built in SwiftUI with Liquid Glass and needs **iOS 26 or later**, so it runs on iOS 27.

## What it does

- **The wheel.** Your photos sit on a curved wall that keeps turning slowly by itself. Drag or flick it to spin it. It eases to a stop on the nearest photo, and you feel a small haptic tick as each photo passes the centre. Tap a side photo to bring it to the centre. Tap the centre photo to open it at full resolution. The date of the centre photo is shown at the top.
- **Parallax and glare.** Tilt the phone and the whole wheel leans with it. Each picture also shifts inside its frame, and a band of light slides across the glossy surface. The background glows with the colours of the current photo. If Reduce Motion is on, these effects are turned off.
- **Left menu (dice button).** The button turns into a Liquid Glass panel. Pick Cozy, Moody, Bright, Intense or Any mood, and set how many photos you want. Each photo's mood is worked out from its colours when you import it. You then see a random set of photos, each with a **Change** button to swap it for another, and a **View the set** button.
- **Right button (grid).** Shows all your photos in a grid that you can filter by mood. Tap a photo to open it full screen, or tap **Select**, pick photos in the order you want, and tap **View N**.
- **Enjoy the view.** Your chosen photos appear as a fanned stack with a list beside them. The top photo is loaded in high resolution and tilts and catches the light as you move the phone. Swipe the stack to flip through, or use **Slideshow**. Tap a photo to zoom into the full-resolution viewer, where you can swipe between photos, pinch or double-tap to zoom, and share.
- **Storage.** Photos are added with the iOS photo picker, so the app never asks for access to your whole library. The original files are copied into the app at full resolution. Removing a photo in Spin does not delete it from the Photos app.
- **Orientation.** Works in both portrait and landscape.

## Getting the .ipa

You can't build an `.ipa` without Apple's Xcode, which only runs on macOS. There are two ways to do it.

### Option A: GitHub builds it for you (no Mac needed)
1. Create a **private** GitHub repository and upload everything in this folder, including the `.github` folder.
2. Open the **Actions** tab, choose **Build IPA**, and click **Run workflow**.
3. After about 5–10 minutes, download **Spin-ipa** from the finished run and unzip it to get `Spin.ipa`.
4. Install it with **Sideloadly** or **AltStore** on a Windows PC or Mac, signing in with your Apple ID. Your iPhone needs **Developer Mode** turned on (Settings → Privacy & Security).

The `.ipa` is built unsigned. Sideloadly or AltStore signs it with your Apple ID when you install it. With a free Apple ID the app stops opening after **7 days**, and you install it again to renew it. A paid developer account ($99/year) extends this to one year.

### Option B: Build on a Mac
```bash
brew install xcodegen
xcodegen generate
open Spin.xcodeproj
```
In Xcode, open Signing & Capabilities, choose your Team (your Apple ID), plug in your iPhone and press Run. To export an `.ipa`, use Product → Archive → Distribute App.

## Project layout
```
Spin/App          App entry point
Spin/Model        Photo store, image import, EXIF dates, mood detection
Spin/Motion       Tilt sensor that drives parallax and glare
Spin/Wheel        Wheel spin physics (120 Hz) and the curved wheel view
Spin/Components   Glossy cover, Liquid Glass buttons, background glow
Spin/Views        Root screen, mood menu, set picker, spin view, library grid, full-res viewer
project.yml       XcodeGen project definition
```
