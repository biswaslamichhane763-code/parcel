# Parcel Stack

A single-player, offline cargo packing puzzle for Android, built in Flutter.

## Run

```sh
flutter pub get
flutter run
```

To create an installable development APK:

```sh
flutter build apk --debug
```

The APK is written to `build/app/outputs/flutter-apk/app-debug.apk`.

## How to play

Drag parcels from the tray onto the truck bed, or tap a parcel and then a grid
square. Rotate the selected parcel to fit. Parcels on the board can be selected
and moved. Pack every parcel to complete a delivery; empty cells are allowed.
Undo and Restart are always available. Restart asks before clearing a board with
progress.

Thirty levels, completed deliveries, the active layout, and the haptics setting
are stored locally with `shared_preferences`. The game uses no server or
downloaded assets. `lib/game.dart` contains the rules and deterministic level
data; `lib/main.dart` contains the screens and artwork.

Daily Delivery offers a fixed puzzle for each local calendar date from a
30-puzzle pool. Its board and completion record are saved separately from the
campaign. A completed daily puzzle can be replayed without another completion.
The date is captured when the session opens, so a finish after midnight counts
for that session's date.

Daily Delivery records active play time, committed moves, and hints. The first
result for each date is kept locally and can be reopened from Home. Replays make
their own result cards. A card uses the closed cargo truck artwork to hide the
solution, exports to a temporary PNG, and opens the platform share sheet with a
text-only fallback. The game does not need a network connection to create or
share the card.

Hint searches the current board in a background isolate. It shows a gold ghost
for one possible placement; the player still places the parcel. If the current
board has no completion, it highlights the newest parcel whose removal restores
a solution, or suggests Undo or Restart. The search has a short time budget and
can be retried if it times out.

Endless Cargo starts with a 5×5 bay and a tray of three seeded parcels. Emptying
the tray generates the next three. Complete rows and columns clear together;
surviving parcel cells stay exactly where they were. Each placed cell scores 10,
each cleared line scores 50, and a placement that clears multiple lines gets a
25-point bonus. Parcel shapes grow more varied as the score rises. The run,
random generator state, undo history, and personal best are saved separately
from campaign and Daily Delivery. Home offers Resume or a confirmed New Run.
The Endless hint highlights one legal move from the current tray.

## Checks

```sh
dart format lib test
flutter analyze
flutter test
```
