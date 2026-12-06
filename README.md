# Omarchy Bar Scroll

Bar Scroll adds configurable mouse-wheel gestures to the built-in Omarchy bar. It uses an invisible, zero-size bar entry to attach to each bar surface. Tested against Omarchy 4.6.0 during development.

The current prototype logs vertical wheel events in the empty parts of the bar. The test suite also exercises widget-first and override delivery before those modes are connected to settings.

## Development

Validate the manifest and exercise wheel delivery using Qt Quick Test.

```sh
omarchy plugin validate .
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests
```

The adapter observes the built-in bar's visual scene structure. Keep host-specific checks in the adapter and validate them with each Omarchy release before expanding the compatibility statement.
