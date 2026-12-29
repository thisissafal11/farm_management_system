# FarmMS mobile

See the [project guide](../README.md) for server setup, API configuration and emulator tests.

The Flutter client uses the server session in [api.dart](lib/api.dart). [modules.dart](lib/modules.dart) defines each form and record summary. [editor.dart](lib/editor.dart) loads farm-specific selectors and submits editable fields. [home.dart](lib/home.dart) handles farm selection, reminders and navigation.

Run `flutter analyze` and `flutter test` from this directory. The Android debug build uses the emulator host alias by default.
