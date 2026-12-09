# Corkboard

A small macOS corkboard for tasks: five columns (To Do, Started, Doing, Finished, Killed)
and cards you drag between them.

## Run it
In Terminal:

    cd ~/github/corkboard
    ./build.sh            # build and open the app
    ./build.sh install    # build and copy it into /Applications

This needs only Apple's Command Line Tools (the script offers to install them).
With full Xcode you can instead open `Corkboard.xcodeproj` and press Command+R.

## Using it
- **New task:** double-click empty space in a column, or Command+N.
- **Quick add from any app:** Control+Option+Space (also in the menu-bar icon).
- **Move:** drag a card to another column, or onto another card to slot it next to that card.
- **Edit:** double-click a card, or right-click › Edit….
- **Undo / redo:** Command+Z / Shift+Command+Z.
- Cards in the first three columns slowly yellow after a week without moving.
- **Projects:** pick one when creating or editing a task (or make a new one there); manage them in Settings. Shown as a coloured dot or a tinted card.
- **Look:** column symbols, font and text size are in Settings.
- **Open at login:** Settings › General.

## Where your tasks live
`~/Library/Application Support/Corkboard/board.json`, saved after every change.

## Code layout (`Corkboard/`)
- `CorkboardApp.swift` – app entry point, window, ⌘N menu command
- `Models.swift` – `Card`, the five `CardStatus` columns
- `BoardStore.swift` – the list of cards, moving/adding/deleting, saving to disk
- `BoardView.swift` – the board and its columns
- `CardView.swift` – a single card (drag, drop, right-click menu)
- `CardEditor.swift` – the new/edit task sheet
- `Theme.swift` – colours and the cork background

## Icon
`Icon/AppIcon.icns` is drawn by `Icon/draw_icon.py` (Python + Pillow); `build.sh` copies it into the app.
