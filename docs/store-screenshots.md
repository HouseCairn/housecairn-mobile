# App Store screenshots

The screenshots of the App Store page are drawn by the app itself, from the code on `main`:
the real screens, the Manrope font, the theme, and the words of the ARB files, in English and
French, on an invented home. `tool/store_screenshots/store_screenshots_test.dart` renders them
as widget tests; it is not part of `flutter test`, which only reads `test/`.

## Regenerate

After a change of the words or of the look of one of these screens:

```sh
flutter test tool/store_screenshots
```

The images are written to `build/store_screenshots/<locale>/<device>/NN-<screen>.png`, or under
the directory given by `STORE_SCREENSHOTS_DIR`:

```sh
STORE_SCREENSHOTS_DIR=/path/to/shots flutter test tool/store_screenshots
```

Look at every image before uploading it in App Store Connect (App Store, the version, Previews
and Screenshots, one set per language).

## What is drawn

| Device folder | Size (pixels, portrait) | App Store Connect display | Logical size, density, safe areas |
|---|---|---|---|
| `iphone-6.3` | 1206 x 2622 | iPhone with Dynamic Island, medium display (6.3") | 402 x 874 at 3x, 62 above, 34 below |
| `ipad-13` | 2064 x 2752 | iPad 13" display | 1032 x 1376 at 2x, 24 above, 20 below |

These are the two sizes App Store Connect requires (iPad only because the app runs on iPad,
`TARGETED_DEVICE_FAMILY = 1,2`); it scales them down for the smaller displays. Source:
[Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications),
App Store Connect Help, read on 2026-12-27. The PNG files are RGB, with no alpha channel, which
App Store Connect refuses.

The safe areas leave the place of the status bar and the camera at the top, and of the home
indicator at the bottom, as on the device; nothing of the device itself is drawn.

The five screens, in this order, for each device and language:

1. `01-today`: To do, with two tasks overdue, those of the week and the banner of what is to buy;
2. `02-home`: Home, the tiles of the rooms with their state;
3. `03-room`: the kitchen, its tasks, what is to buy for it, its items;
4. `04-stock`: Stock, the list To buy first;
5. `05-project`: a project under way, its tasks and its budget.

The screens use the controls of iOS (`debugDefaultTargetPlatformOverride`), at text size 1.

## The demo home

`tool/store_screenshots/demo_home.dart` writes the home in the language of the screenshot:
*Linden House* in English, *Maison des Tilleuls* in French, seven rooms, five items, two
contractors named by their trade, eleven upkeep tasks (two overdue, one due today, the others in
the coming weeks), six stock articles of which four are to buy, and a project, *Repaint the living
room*, with three tasks, three budget lines and an accepted quote. The day is the one of the
tests (2026-11-14). Everything is invented: no person, no address, no brand.

## Known limits

The app has no layout of its own for the iPad: the iPad images show the phone layout over the
width of the screen. Rows and buttons run across the whole width, the text is small for the
screen, and Home leaves the lower half of the page empty under its seven tiles.
