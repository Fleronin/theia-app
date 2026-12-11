# THEIA Prototype

THEIA is a Flutter prototype of an Android indoor-navigation app for blind and visually impaired users, with voice, audio and haptic guidance, where the backend, beacons and emergency services are all simulated.

## Prerequisites

- **Flutter SDK 3.50.2 or newer** (stable channel, includes Dart 3.14.2). The project requires Dart `^3.14.2`.
- **Android Studio** with the Android SDK, Android SDK Platform-Tools and Android SDK Command-line Tools installed. The prototype only targets Android.
- **JDK 17 or newer**. The JDK bundled with Android Studio works.
- **An Android device or emulator**:
  - Emulator: create one in Android Studio under *Device Manager*. Use a system image with Google Play so that text-to-speech and speech recognition are available.
  - Physical device: turn on *Developer options* and *USB debugging*, then connect it by USB.
- Accept the Android licenses once with `flutter doctor --android-licenses`.

Run `flutter doctor` and make sure the **Flutter**, **Android toolchain** and **Android Studio** checks pass before you continue.

## Running the prototype

### Linux

```bash
# 1. Go to the prototype folder
cd Phase-2/theia-prototype

# 2. Fetch dependencies
flutter pub get

# 3. Start an emulator (skip this if a phone is connected)
flutter emulators                 # list available emulators
flutter emulators --launch <emulator_id>

# 4. Check that the device is visible, then run the app
flutter devices
flutter run
```

If the emulator fails to start, check that KVM is enabled and that your user is in the `kvm` group.

### Windows (PowerShell)

```powershell
# 1. Go to the prototype folder
cd Phase-2\theia-prototype

# 2. Fetch dependencies
flutter pub get

# 3. Start an emulator (skip this if a phone is connected)
flutter emulators                 # list available emulators
flutter emulators --launch <emulator_id>

# 4. Check that the device is visible, then run the app
flutter devices
flutter run
```

On Windows, a physical phone may need its manufacturer's USB driver (or the Google USB Driver from the Android SDK Manager) before `flutter devices` lists it.

If more than one device is connected, pick one with `flutter run -d <device_id>`.

## Demo accounts

| Role      | Username    | Password |
|-----------|-------------|----------|
| User      | `dana`      | `1234`   |
| Caretaker | `caretaker` | `1234`   |

## Running the tests

```bash
flutter test
```
