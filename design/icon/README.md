# App icon — Manager for Outline

A white **key** on a teal-to-indigo gradient. The key's bow is an *outlined ring*
(a nod to "Outline"); the shaft has two teeth. The key is the thing this app
manages — an Outline access key.

```sh
swiftc -O design/icon/make_icon.swift -o /tmp/make_icon
/tmp/make_icon design/icon/out
```

Writes `icon-1024.png` (primary), `icon-1024-dark.png` (dark appearance) and
`icon-1024-tinted.png` (grayscale for iOS tinted mode). Copy all three into
`App/Assets.xcassets/AppIcon.appiconset/` (the asset set already references them,
so iOS 17's single-size appicon picks up the light / dark / tinted variants).

The gradient and glyph colors are defined in `make_icon.swift`
(`rgb()` calls in `makeIcon`). The accent color used in the app UI
(`App/Assets.xcassets/AccentColor.colorset`) is the same indigo as the gradient's
lower end.
