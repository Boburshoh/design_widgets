# design_widgets example

A page of `DesignRectangle` and `DesignText` layers: smoothed corners, an outside stroke, inner and drop shadows,
outlined text, linear and radial gradients, and progressive blurs.

```sh
flutter run
```

The texts use Roboto, under the Apache License 2.0; its licence is in `fonts/Roboto_LICENSE.txt`.

After changing the page, redraw the package's screenshot, `screenshots/example.png`, which the README and pub.dev
show:

```sh
flutter test tool/screenshot.dart
```
