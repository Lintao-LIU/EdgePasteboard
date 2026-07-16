# Icon Composer layers

Each appearance folder contains three aligned 1024 × 1024 transparent PNGs:

1. `background.png`
2. `history-cards.png`
3. `clipboard.png`

In Icon Composer, create a macOS icon, add the layers in that back-to-front order,
and assign `Default`, `Dark`, and `Mono` to their matching appearance folders.
Keep `Resources/AppIcon.icns` as the macOS 14 fallback until the exported `.icon`
has been verified in Finder, the DMG, System Settings, and the About panel.

Regenerate the layers with:

```sh
swift Tools/generate_icon_layers.swift Resources/IconComposer
```
