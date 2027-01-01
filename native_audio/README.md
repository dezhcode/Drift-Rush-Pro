# Native DriftTurbo audio
The approved renderer is a continuously generated inline-six turbo engine (not a recording).
Godot sends RPM, throttle, load, boost, gear, speed and ignition cut at runtime to the
Revforge sound-only interface. Independent tire audio is mixed by each rear-wheel slip.
The first public version includes Linux x86_64 and Android ARM64 native libraries.
Android library cross-compilation and ELF checks passed; no new APK or handset test has been performed. Other platforms fall back to the
previous loop-based engine until their native port exists.

## Rebuild
Run from the repository root with Python 3, SCons and a C++20 compiler. The exact upstream
archives are vendored and their SHA-256 digests are checked. No credentials are required.

```sh
python3 -m pip install scons
python3 native_audio/build_native.py linux
# Android NDK r28b installed, Linux host, API 24+:
ANDROID_NDK_ROOT=/path/to/android-ndk-r28b python3 native_audio/build_native.py android
```

The build produces a local shared library and registers its platform in
`DriftRush/turbo_native/drift_turbo.gdextension`. For Android export, enable ARM64
and use the existing Godot export preset. The script does not export or sign an APK.
Use Godot 4.8 (the C++ binding compatibility floor is 4.5). Test on-device before release.

## Licenses / upstream
- Revforge, Wasabules, MIT: https://github.com/Wasabules/revforge/tree/6f1ed77812684fe9261fe11d90030d81c16dbc0f
- Godot-cpp 4.5 stable, MIT: https://github.com/godotengine/godot-cpp/tree/e83fd0904c13356ed1d4c3d09f8bb9132bdc6b77
- Exact source ZIPs and original license notices are under `vendor/`. The Android NDK toolchain notices are also included. Copies
  accompany linked binaries in `DriftRush/turbo_native/`.
- Game-specific bridge, driver profile and configuration are part of Drift Rush.

## Validation
`tests/simcade.gd` exercises both rear wheels, corner recovery, chassis and the native sound.
`DriftRush/native_demo.gd` is the recorded stage 11 gameplay test; run it with Godot's Movie Maker.
Set DRIFT_AUDIO_SEED to reproduce a test's driver decisions; production uses a fresh RNG.
