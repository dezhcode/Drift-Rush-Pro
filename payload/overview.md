# Drift Rush GP Pro 0.10

Drift Rush GP is an offline, portrait racing game for Android. The Forest Cup and Pro Cup have 24 stages and 72 stars in total. They combine eight different illustrated terrain sections. This package includes the Godot 4.8 project, edited audio, editable Blender 4.3 scenes, rendering scripts and tests.

## Download

[Install Android ARM64 (51 MB)](https://github.com/dezhcode/Drift-Rush-Pro/releases/download/v0.10.0/DriftRush-0.10-ARM64.apk) · [Listen to the V8 preview](https://github.com/dezhcode/Drift-Rush-Pro/releases/download/v0.10.0/DriftRush-0.10-V8.mp3) · [All release files and checksums](https://github.com/dezhcode/Drift-Rush-Pro/releases/tag/v0.10.0)

Requires Android 7.0 or later on an ARM64 device. Install over the 0.9 Pro build to retain your progress. For a test drive, choose **Stage Select → Pro Cup → Practice → 24**.

## Start driving

The car accelerates automatically. Hold to catch the cable before a turn. Release when the ring turns white. Three perfect turns in succession activate nitro.

To edit the game, import [DriftRush/project.godot](DriftRush/project.godot) in Godot 4.8. The [Blender scenes](build/) and [automated tests](tests/) are included.

## Race setup

Tap the sliders at the top right of the starting grid or above the pause panel. High is the default. Settings are saved in the same profile as your stage records. The caps below are targets. Device refresh, battery settings and GPU load affect the achieved frame rate.

| Preset | FPS cap | Smoke limit | Peripheral blur | Environment |
| --- | --- | --- | --- | --- |
| Low | 30 | 49 | Off | Single shadow, static paint, lighter particles |
| High | 60 | 92 | 3 taps | Moving reflections, tire shadows and wind |
| Ultra | 60 or 120 | 122 | 7 taps | Extra volumetric smoke layers, paired reflection samples, full particle density |

The simulation runs at 120 integration steps per second on every preset. The optional Ultra switch requests 120 Hz physics and rendering. It's safe to change quality while paused. Controls, stage targets, star awards and steering assistance are unchanged across profiles.

## Test routes

Choose Stage Select and enable Practice. Stage 01 is the daytime forest. Stage 04 features amber evening light and autumn leaves. Stage 07 opens on a daylight mountain shelf. Stage 24 opens on that snowy pass at night and runs into the illuminated tunnel after three corners. Lighting is set per stage. The environment uses pre-rendered Blender passes and real-time 2D shaders. Glass reflections sample the current landscape, and smoke uses layered sprite volumes. The asphalt remains dry.

## V8 update

The engine bank uses ten edited ElevenLabs effects from the Ferrari, Engine Rev, Gear Shift, Race Car and Car Revving sound collections. These are designed effects, with no claim of a particular vehicle recording. The original game uses no automaker badges. The detailed source list and URLs are in ref/engines.json. The older ElevenLabs tire stem remains. Ambient forest and stadium cues remain from the earlier mix.

Run stage 01 for the standing start, second to third cruise shift and downshift. Choose Stage Select, Pro Cup, Practice and 24 for the full acceleration sweep, six gears, two rapid downshifts under winch load and the tunnel exit burst. Run the movie.gd test to exercise both cases. It emits a trace of frame, stage, gear, speed in km/h, virtual RPM, engine load percent and hook state. Save stdout beside demo.avi as demo.log and run `python3 tests/audio_check.py demo.avi` to check the trace with the audio.

The drivetrain follows wheel speed, tire slip, winch tension, acceleration and the boost envelope. Cruise, corner entry, corner exit and shifting have different load states. The engine bank uses retimed firing cycles, waveform-matched loop seams, a bass layer for the exhaust and a separate intake layer. Ignition cut, clutch recovery, overrun, shift clicks and rev matching are separate events. Simulation, one-finger control, automatic throttle and star rules are unchanged.

## Sound rebuild

All processed game effects are included in DriftRush/audio. No rebuild or network is necessary to play. The optional v8_audio.py script downloads source samples from the public ElevenLabs library and produces the new bank. Install NumPy, SciPy, FFmpeg and curl. To regenerate all sound assets, run sound.py, air.py, mix.py and finally v8_audio.py in that order. Audio attribution is in DriftRush/type/Credits.txt.

## Driving model

- Straight-line targets increase from 60 to 180 km/h. Boost can briefly exceed the target. The scale in track units per metre decreases with speed to allow longer effective lines and radii without shrinking the car below phone size.
- Four tire contact patches have load transfer, saturating grip and slip. The cable model uses a damped winch, stored tension and an exit impulse. Front countersteer follows tire flow. The rear slides for about 0.25 to 0.60 seconds after release. Extreme over-rotation beyond 60 degrees can cause a spinout.
- Two 1/120 s substeps per 60 Hz tick or one per 120 Hz tick separate body yaw from velocity. This is an arcade model. A second simulation predicts the white cue with an allowance of 200 ms in Forest and 150 ms in Pro. Only the player can release the cable.
- Tire temperature and slip drive side smoke, trails and dust. Camera roll, follow delay, zoom and peripheral blur respond to load and speed. Engine load, wheelspin, shifts, downshift blips, tunnel echoes and tire sounds share the driving state.

| Stages | Target km/h | Tire grip | Fraction of small exit errors corrected |
| --- | --- | --- | --- |
| 1–3 | 60–75 | 100% | 35% |
| 4–6 | 80–90 | 92% | 25% |
| 7–9 | 96–110 | 85% | 15% |
| 10–12 | 116–130 | 78% | 5% |
| 13–20 | 132–150 | 72% | 0% |
| 21–24 | 156–180 | 68% | 0% |

## Play

Press and hold anywhere on the track to start. The car accelerates automatically. Hold before each turn to connect to the anchor. Release when the ring turns white, then hold again before the next turn. The side of the screen you touch does not matter. Three perfect turns in a row activate nitro.

Tap the grid or Stage Select to choose an unlocked stage. Turn on Practice before picking a stage to try even locked courses without changing your progress or records. The button in the top left pauses the race. Hold to Resume keeps a connected cable engaged until you lift your finger. On desktop, use the left mouse button or Space. P pauses, R restarts and M toggles sound.

Finish to earn one star. Get perfect exits on at least half the turns to earn two stars or at least 80 percent for three. The best score and highest star rating are saved separately for each stage. Scores start at 100 for a normal turn, 250 for a big angle, 350 for a close pass and 500 for a perfect exit. Clean drifts of at least 36 degrees score 750. At 44 degrees or more, an especially precise release earns 1000. Only the highest applicable award counts. The multiplier caps at ten.

## Run and build

Open DriftRush/project.godot in Godot 4.8 and run the main scene. All required visual and audio assets are included. The Android preset builds an unsigned ARM64 package. Configure the Android SDK and matching export templates, then sign your local build with your own key. The signing key used for the distributed test APK is not included.

The Android app ID is com.dezhcode.driftrush.grandprix.pro. This build updates the signed 0.9 Pro package in place. Version 0.7 keeps separate saves. Progress, best scores, the current stage and audio preferences live in user://valley.cfg. The version code is 12.

## Source guide

- DriftRush/rush.gd draws the interface, handles input, mixes sound, places track sections and manages progression. NAMES and STAGES use the same stable stage IDs. The stage picker computes hit areas and positions with the same function.
- DriftRush/dynamics.gd simulates the elastic cable, yaw, slip angle and steering. There is a limited correction within the release window for one-touch play.
- build/Racer.blend contains the yellow coupe. Sixteen lighting angles are blended at runtime. The front wheels are hidden during body rendering and drawn separately for countersteering.
- build/ForestCircuit.blend and build/MountainMist.blend contain the dry circuit and volumetric light pass. build/Anchors.blend contains the anchor models.
- DriftRush/flow.gdshader blurs the edges of the environment with camera motion. The player car and UI stay sharp. The paint and bloom shaders use a fitted filmic curve. Contact shadows, tire trails, particles and cable effects run in Godot.
- Font and audio credits are under DriftRush/type. The engine and tire effects use edited ElevenLabs clips. Optional audio scripts are sound.py and air.py. Only rebuilding the external audio stems needs a network connection. See ref/sounds.json.

## Optional asset rebuild

Run from the folder containing this file. Building textures requires Python with NumPy and SciPy. Rebuilding replaces generated artwork. The original renders are already provided.

```bash
python3 track.py
python3 maps.py
blender -b -P landscape.py
blender -b -P vehicle.py
blender -b -P fog.py
```

## Tests

Use an isolated user directory. The English UI test runs with a Persian system language override, checks all 24 names, locked and unlocked cards, pause and resume, audio, results and navigation. To capture actual frames, run graphics.gd with a window and set CAPTURE_PATH to an existing directory. The pro.gd run drives both cups through the regular touch interface.

```bash
godot --headless --path DriftRush --import
export XDG_DATA_HOME="$(mktemp -d)"
export DRIFT_ISOLATED=1
for test in handling scoring reload english controls graphics pro
do
    godot --headless --language fa --path DriftRush --script "$PWD/tests/$test.gd" || exit 1
done
```

Set TRACK_ONLY=1 when running pro.gd for a faster pass over all 327 turns that samples camera motion every five frames and skips audio and particle updates. The other checks use the full scene.

For a short scripted demonstration, run `godot --path DriftRush --script "$PWD/tests/movie.gd" --fixed-fps 60 --write-movie "$PWD/demo.avi"`. The tests and movie recorder are outside the exported game.
