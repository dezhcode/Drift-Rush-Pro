# Drift Rush GP Pro 0.16.3

Drift Rush GP is an offline, portrait racing game for Android. Season 01 has 80 stages and 240 stars; nine future seasons are locked. They combine ten different illustrated terrain sections. This package includes the Godot 4.8 project, edited audio, editable Blender 4.3 scenes, rendering scripts and tests.


## Dynamic engine audio in 0.16.3 (source update)

Real-time inline-six turbo engine synthesis using MIT-licensed Revforge.
The drivetrain follows road speed, driven wheel speed, gear, throttle, load and boost. No repeating engine WAV loop on the native path. Throttle corrections, gear changes, per-wheel skid sound, turbo spool, and afterfire vary between runs without changing the race line. A new stage seeds a separate audio RNG. The most recent game test covered two distinct sound renders of the same route with identical motion and zero native buffer skips.

Prebuilt Linux x86_64 and Android ARM64 extensions are included. See [Native engine build](native_audio/README.md) for reproducible compilation and dependency notices. Android cross-compilation and 16 KiB ELF alignment passed; physical Android audio performance still needs verification. On platforms without a built native extension, the previous engine is a compatibility fallback, not the new approved sound. No Android APK accompanies this source update.

## Bridge approach fix in 0.16.2

- Removed incorrectly oriented, overlapping longitudinal bridge joints, and added smooth grade transitions to both loop overpasses. The straight asphalt and painted edges continue across each approach; the underpass retains its existing occlusion and cast shadow.
- Re-rendered only the neighborhoods of terrain sections 03, 08 and 09 from the existing Blender scene. `structures.py` and `crossing_geometry.py` generate the new deck geometry; `tools/rebake_crossings.py` and `tools/apply_crossing_bakes.py` reproduce the localized bake using the original 0.16.1 terrain plates and original editable ForestCircuit scene.
- No road plan, simulation, score, season, or car changes. Version code 26; the Android preview uses the same package and signing identity as 0.16.1, so it can update that installation. Stage 11 was rendered in the actual Godot scene on both passes; the crossing regression passed at both viewport sizes. Physical-device testing remains pending.

## Season 01 merge in 0.16.1

- Exact 0.16.0 Season 01 campaign and lobby: 80 distinct normal-difficulty routes, 10 season slots (2–10 locked), 240 stars, 7 pages, actual stage thumbnails and lobby-only garage/cover art.
- Base 0.15.0 Simcade solver, independent four-wheel loads/slip, engine mix, gyroscope, chassis, road textures and playable car/rendering remain unchanged. The campaign supplies normal-class speed, grip/assist and timing settings; these are level parameters, not a replacement of the solver. The original 24 routes preserve their order and save slots. Old best scores may not be comparable after new stage difficulty settings.
- Source keeps the standard preview package name; the separately signed 0.16.1 test APK uses an independent package ID and does not overwrite existing installations or transfer their saves automatically.
- Test navigation via `tests/seasons.gd`, `tests/garage.gd`. Test simulated routes via `tests/pro.gd` and `TRACK_ONLY=1 STEER_ROUTES=1`. In the merged source, all 80 stages/1,213 corners passed; seasons, garage, steering, handling, English UI, and the Simcade high-speed regression passed. The APK has not been tested on a physical phone.

## Testing the Android preview

Install the ARM64 preview on Android 7.0 or later. The separately signed 0.16.1 preview installs alongside earlier builds. The earlier 0.10 application has a different package ID. Choose Stage Select and enable Practice to try every stage without changing records.

## Simcade handling in 0.15.0

Tilt steering, one-finger drifting and the existing courses carry over. Try Stage 01 for a slow entry, Stage 14 for a sustained left drift and Stage 24 for braking after sixth gear. The cable still guides the racing line through each turn. The front wheels countersteer automatically. Lifting releases the cable and the tail continues rotating briefly before recovering. The throttle is automatic.

- The white timing cue uses the cable tangent. Slip uses the velocity vector, including the radial movement of the cable. The car body has its own angular velocity and a limited angular acceleration. A copy of the complete driving state predicts the exit without advancing the live wheels.
- Entry braking increases front load, reduces available rear grip and tips the body forward. Lateral load transfer affects each tire independently. The four angular velocities are in radians per second. The rear axle can overspeed and the inside tire can spin faster than the outside tire.
- Load and slip speed control tire noise, smoke and tread marks separately on each side. The two rear tires have independent thermal histories. Smoke budgets are unchanged.
- The V8 mix follows rear wheel speed, throttle, gear engagement and load. A lower octave reinforces the engine at speed. Wind continues through the ignition cut. Shift motion follows clutch timing. The camera falls behind during acceleration and eases back before each anchor.
- The same scoring thresholds apply. The new angles can change the tier a turn earns. This is a guided arcade model, with the original 60° spinout rule.

### Reproduce the handling and sound checks

After importing the project, run these from the source root with Godot 4.8, FFmpeg and NumPy installed.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path DriftRush --script "$PWD/tests/simcade.gd"
AUDIO_ONLY=1 RUSH_MIX="$PWD/mix.wav" godot --headless --path DriftRush --script "$PWD/tests/record_mix.gd" > mix.log
python3 tests/audio_check.py mix.wav
```

The original 0.15.0 benchmark used a fixed 650-unit radius in both directions. These historical values reflect the earlier stage difficulty profile, not Season 01. Actual angles vary by approach and radius.

| Stage | Slip at 0.1 s | Slip at 1.2 s | Slip 0.2 s after lift | Rear tread speed relative to road |
| --- | ---: | ---: | ---: | ---: |
| 01 | 2.4° | 27.4° | 12.7° | 1.18–1.20× |
| 12 | 6.4° | 42.7° | 33.5° | 1.19–1.26× |
| 24 | 5.8° | 50.0° | 44.7° | 1.20–1.28× |

The audio test records the master bus for 16.2 seconds. It starts on Stage 01 and switches to Stage 24 at about 6.3 seconds. The check compares recorded levels with the simultaneous gear and RPM trace.

## Tilt steering in 0.14.0

- Hold the phone in portrait at a comfortable angle and tap to start. Starting or resuming sets the neutral angle. Pause and resume to set a new centre.
- Lower the right edge to steer right or the left edge to steer left. After steering, level the phone to return towards the middle of the road. The first 2° ignore hand tremor. At 18° the car aims for the full steering range.
- Press and hold the road before the bend, including the area where the steering wheel used to be. Only your original press owns the drift. Lift when the ring turns white. The rope controls the bend and steering becomes available again 120 ms after release.
- DriftRush/tilt.gd combines angular velocity with the gravity vector, using the accelerometer if gravity is unavailable. The input filter runs at the physics tick rate. Devices without a gyroscope can still steer using gravity or acceleration. With no valid measurements, one-touch drift remains available.
- On a physical Android device, check both tilt directions, recentering after pause and long holds through the stage 14 loop. The headless tests use simulated readings.

## Longer drifts and split levels in 0.13.0

- Pick Pro Cup stage 14, Clover Pass, for a 275° left drift. Take the lower road first. Keep holding the cable around the loop, then lift on the white cue to cross the bridge. Forest Cup stage 06, Maple Loop, has a 249° right drift. Each loop uses one press. Stage 24 includes both.
- Stage 04, Autumn Run, opens with a diagonal overpass. Stage 07, Snow Pass, features a bridge across a mountain gorge.
- Curve radii range from 535 to 860 track units. Entry and exit curvature both ramp over up to 110 units. The cable and road share the same centre. Camera framing tracks the active anchor and eases back to the car on release.
- The road is sampled in driving order. Both axles and each release use distance along this path, including sections running back down the screen. The upper deck passes over the car on approach. Its silhouette, shadow and sound change as the car emerges and returns on the upper road.
- The 24 stage slots keep their unlocks, stars and previous scores. Courses and corner counts have changed, so old record scores may not be directly comparable.

## Circuit scenery in 0.12.2

In Practice, select Stage 04 to see all three braking boards approaching the first turn. Stage 05 includes rail-mounted boards beside the bridge. Stage 24 shows the illuminated timing line at night. The finish stripe is centred on the existing race trigger. The stage routes, scoring, car controls and physics are unchanged.

The folded signs, individual spectators, five stepped seating tiers, amber timing lights and animated chequered cloth are modelled in build/Trackside.blend. To regenerate the plates from the source root, run `blender -b -t 6 -P trackside.py` and `godot --headless --path DriftRush --script ../tools/grid.gd`, then import the project again. The mobile build draws the baked textures and plays eight cloth frames on High and Ultra. Low uses a still frame. Run `godot --headless --path DriftRush --script ../tests/trackside.gd` to check the placements and textures.

## Vehicle lighting and grip

- Each of the four projectors uses its own mounting point, projected from the 12-degree orthographic camera in vehicle.py. The main and close-range beams share the same local transform as the car shell. Their directions follow the body throughout countersteer. A brightness mask confines the strongest light to the lens and light guide pixels.
- The front wheels and body yaw respond gradually to changes of direction. Load on the sliding tires reduces speed and changes the rumble, suspension and tire sound. Drag falls off as the rear regains grip. A low-pass filter on angular acceleration softens the transition onto and off the cable.
- Projectors and tail lamps respond automatically to dawn, dusk, night and tunnel entrances. The paired beams turn with the body. During hard deceleration the rear lights and centre brake strip brighten. Bright daylight keeps the projected beams off.
- The car, roads, existing stage progress, scoring rules and soft shadow atlas carry over from the previous release.

## Softer car shadows in 0.11.1

The 0.11.1 preview uses the same Android package as 0.11 and can update it when signed with the same key. The 0.10 installation remains separate. Physics, scoring, car colour, stages, sounds and controls are unchanged.

The shadow uses a 32-direction atlas projected from the actual Blender body. The projected light source softens the edges of higher parts more than lower ones. The car interpolates between adjacent directions as it turns. In shade the direct component weakens. In the tunnel, the direct component fades out and the ambient occlusion and tire contact patches remain. The front patches follow the steering angle.

The baked atlas is included. To rebuild it from the project root on Linux, install Blender 4.3, a C++17 compiler with OpenMP and FFmpeg, then run `bash tools/rebuild_shadow.sh` and reimport the project. Each of the 32 cells contains two sun elevations in red and green and ambient occlusion in blue. Keep this data texture lossless with mipmaps disabled. All light integration happens offline.

For a quick check, use stage 01 for direct sunlight, 04 for longer evening shadows and 24 for the tunnel. With the phone in portrait mode, watch the road near the side mirrors and rear bumper while releasing the cable.

## Changes in 0.11

- The yellow 07 coupe has new headlamps, carbon parts, bonnet extractors, window seals and a rear diffuser. Blender bakes ambient occlusion into 32 directional plates at 288 × 498. A separate data texture carries the surface normal and masks for paint, glass and brake LEDs.
- Light on the road and body shares the same world coordinates. Daybreak, noon, sunset and night have different projected shadow vectors. A filtered silhouette falls away at the tunnel entrance, while the four tire contact patches stay on the road. Passing lamps line up with the illuminated tunnel walls.
- Brake lamps brighten during deceleration. The suspension follows longitudinal load and lateral roll. The camera looks toward the next turn. Tire contact, grip recovery, gearing and close passes affect camera movement and vibration. Smoke responds to heat and the wake behind the car.
- Under **Race setup**, tap **Haptics** to cycle between Off, Soft, Normal and Strong. This setting is independent of audio. Some phones apply only the duration of a vibration. The gameplay simulation, release window, scores and stage unlocks are unchanged from 0.10.

## Race setup

Tap the sliders at the top right of the starting grid or above the pause panel. High is the default. Settings are saved in the same profile as your stage records. The caps below are targets. Device refresh, battery settings and GPU load affect the achieved frame rate.

| Preset | FPS cap | Smoke limit | Peripheral blur | Environment |
| --- | --- | --- | --- | --- |
| Low | 30 | 49 | Off | Single light sample, simplified shadows and smoke |
| High | 60 | 92 | 3 taps | Blended paint, moving reflections, canopy shadows and textured tire marks |
| Ultra | 60 or 120 | 122 | 7 taps | Extra volumetric smoke layers, paired reflection samples, full particle density |

The simulation runs at 120 integration steps per second on every preset. The optional Ultra switch requests 120 Hz physics and rendering. It's safe to change quality while paused. Controls, stage targets, star awards and steering assistance are unchanged across profiles.

## Test routes

Choose Stage Select and enable Practice. Stage 01 is the daytime forest. Stage 04 features amber evening light and autumn leaves. Stage 07 opens on a daylight mountain shelf. Stage 24 opens on that snowy pass at night and runs into the illuminated tunnel after three corners. Lighting is set per stage. The environment uses pre-rendered Blender passes and real-time 2D shaders. Glass reflections sample the current landscape, and smoke uses layered sprite volumes. The asphalt remains dry.

## V8 update

The engine bank uses ten edited ElevenLabs effects from the Ferrari, Engine Rev, Gear Shift, Race Car and Car Revving sound collections. These are designed effects, with no claim of a particular vehicle recording. The original game uses no automaker badges. The detailed source list and URLs are in ref/engines.json. The older ElevenLabs tire stem remains. Ambient forest and stadium cues remain from the earlier mix.

Run stage 01 for the standing start, second to third cruise shift and downshift. Choose Stage Select, Pro Cup, Practice and 24 for the full acceleration sweep, six gears, two rapid downshifts under winch load and the tunnel exit burst. Run the movie.gd test to exercise both cases. It emits a trace of frame, stage, gear, speed in km/h, virtual RPM, engine load percent and hook state. Save stdout beside demo.avi as demo.log and run `python3 tests/audio_check.py demo.avi` to check the trace with the audio.

The drivetrain follows wheel speed, tire slip, winch tension, acceleration and the boost envelope. Cruise, corner entry, corner exit and shifting have different load states. The engine bank uses retimed firing cycles, waveform-matched loop seams, a bass layer for the exhaust and a separate intake layer. Ignition cut, clutch recovery, overrun, shift clicks and rev matching are separate events. The throttle remains automatic.

## Sound rebuild

All processed game effects are included in DriftRush/audio. No rebuild or network is necessary to play. The optional v8_audio.py script downloads source samples from the public ElevenLabs library and produces the new bank. Install NumPy, SciPy, FFmpeg and curl. To regenerate all sound assets, run sound.py, air.py, mix.py and finally v8_audio.py in that order. Audio attribution is in DriftRush/type/Credits.txt.

## Original 0.15.0 driving model (historical difficulty table)

- Straight-line targets increase from 60 to 180 km/h. Boost can briefly exceed the target. The scale in track units per metre decreases with speed to allow longer effective lines and radii without shrinking the car below phone size.
- Four tire contact patches have load transfer, saturating grip and slip. The cable model uses a damped winch, stored tension and an exit impulse. Front countersteer follows tire flow. The recovery time parameter ranges from 0.345 to 0.68 seconds depending on speed. Extreme over-rotation beyond 60 degrees can cause a spinout.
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

Tap to start or hold to queue the first drift immediately. The car accelerates automatically. Tilt the phone to steer on straight sections. Hold the road before each turn to connect to its anchor. Release when the ring turns white. Three perfect turns in a row activate nitro.

Tap the grid or Stage Select to choose an unlocked stage. Turn on Practice before picking a stage to try even locked courses without changing your progress or records. The button in the top left pauses the race. Hold to Resume keeps a connected cable engaged until you lift your finger. On desktop, use the left mouse button or Space. P pauses, R restarts and M toggles sound.

Finish to earn one star. Get perfect exits on at least half the turns to earn two stars or at least 80 percent for three. The best score and highest star rating are saved separately for each stage. Scores start at 100 for a normal turn, 250 for a big angle, 350 for a close pass and 500 for a perfect exit. Clean drifts of at least 36 degrees score 750. At 44 degrees or more, an especially precise release earns 1000. Only the highest applicable award counts. The multiplier caps at ten.

## Run and build

Open DriftRush/project.godot in Godot 4.8 and run the main scene. All required visual and audio assets are included. The Android preset builds an unsigned ARM64 package. Configure the Android SDK and matching export templates, then sign your local build with your own key. The signing key used for the distributed test APK is not included.

The preview app ID is `com.dezhcode.driftrush.grandprix.pro.preview` and the version code is 25. The distinct signed preview application ID is `com.dezhcode.driftrush.grandprix.pro.preview.v0161`. Progress, best scores, graphics settings, vibration settings and audio preferences live in `user://valley.cfg`. Keep the original project name for desktop user data compatibility. To update an existing Android installation, use the same application ID and signing key.

## Source guide

- DriftRush/rush.gd draws the interface, handles input, mixes sound, places track sections and manages progression. NAMES and STAGES use the same stable stage IDs. The stage picker computes hit areas and positions with the same function.
- track.py defines ten terrain sections and writes route.json. landscape.py and structures.py render the matching 2016 × 3584 tiles. DriftRush/route_cursor.gd follows nearby segments in road order, preserving the active branch at a crossing.
- DriftRush/dynamics.gd simulates the elastic cable, yaw, slip angle and steering. There is a limited correction within the release window for one-touch play.
- build/Racer.blend contains the yellow coupe. High and Ultra blend between 32 light directions. Low samples the current plate. The front wheels are hidden during body rendering and drawn separately for countersteering.
- DriftRush/chassis.gd tracks pitch, road vibration, grip recovery and body motion. These values never feed back into the steering or cable solver.
- DriftRush/daylight.gdshaderinc is shared by the road and the car. Keep the 288 × 498 colour plate size and the 1408 × 880 shadow atlas size in sync with the texture checks in paint.gdshader. body_surface.png stores signed normal XY in red and green, and material codes in blue. Keep it as a lossless colour texture with automatic normal-map conversion disabled.
- build/ForestCircuit.blend and build/MountainMist.blend contain the dry circuit and volumetric light pass. build/Anchors.blend contains the anchor models.
- DriftRush/flow.gdshader blurs the edges of the environment with camera motion. The player car and UI stay sharp. The paint and bloom shaders use a fitted filmic curve. Contact shadows, tire trails, particles and cable effects run in Godot.
- Font and audio credits are under DriftRush/type. The engine and tire effects use edited ElevenLabs clips. Optional audio scripts are sound.py and air.py. Only rebuilding the external audio stems needs a network connection. See ref/sounds.json.

## Optional asset rebuild

Run from the folder containing this file. Building textures requires Python with NumPy and SciPy. Rebuilding replaces generated artwork. The original renders are already provided. The low-beam texture is generated using Godot.

```bash
python3 track.py
python3 maps.py
blender -b -P landscape.py
blender -b --python-exit-code 1 -P vehicle.py
godot --headless --path DriftRush --script "$PWD/tests/bake_light.gd"
blender -b -P fog.py
godot --headless --path DriftRush --script "$PWD/tests/bake_lights.gd"
godot --headless --path DriftRush --import
```

## Tests

Use an isolated user directory. The English UI test runs with a Persian system language override, checks the Season 01 stage picker, locked and unlocked cards, pause and resume, audio, results and navigation. To capture actual frames, run graphics.gd with a window and set CAPTURE_PATH to an existing directory. The pro.gd run drives all 80 season stages through the regular touch interface.

```bash
godot --headless --path DriftRush --import
export XDG_DATA_HOME="$(mktemp -d)"
export DRIFT_ISOLATED=1
for test in crossings trackside handling simcade scoring reload english controls steering optics graphics chassis shadow pro
do
    godot --headless --language fa --path DriftRush --script "$PWD/tests/$test.gd" || exit 1
done
STEER_ROUTES=1 TRACK_ONLY=1 godot --headless --path DriftRush --script "$PWD/tests/pro.gd"
```

The crossings test drives the first three bends of stages 06, 14, 04 and 07 at two screen heights. It checks both deck passes, camera steps, car and hub framing and progress along the active branch. The trackside test checks sign placement.

The optics test checks the four projector cores in each of 32 imported plates and the beam origins at three pitch levels. The steering test injects sensor readings for three playing postures at 60 and 120 Hz. It checks calibration, dead zone, recovery, sensor fallback, simultaneous touches, OS cancellation and exact drift outcomes. STEER_ROUTES=1 alternates left and right tilt on the straights and sends one-finger drift events.

The chassis test checks the two physics rates, braking, steering load, suspension travel, lighting, tunnel exit, haptics and reset state. Measure frame rate, temperature, input delay and vibration strength separately on the target phone.

Set TRACK_ONLY=1 when running pro.gd for a faster pass over all 1,213 turns that samples camera motion every five frames and skips audio and particle updates. The other checks use the full scene.

For a short scripted demonstration, run `godot --path DriftRush --script "$PWD/tests/movie.gd" --fixed-fps 60 --write-movie "$PWD/demo.avi"`. The tests and movie recorder are outside the exported game.
