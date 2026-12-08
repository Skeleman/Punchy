# Profiler reports (profiler lane → supervisor)

Newest first.

## Triage 11-19 (q155b): main before #540 vs main at #676, 12 request spots. Forest +2.8 ms and village +3.4 ms GPU; the rest no cost

Main 814a4da6 (A, 11-18 morning, before #540) vs main 9f792c3c (B, #676, the main PC's shelf build; the laptop can't build
feb40161, see the FXC note). This covers 136 of the 155 merges since A, which is most of the open 11-17..11-19 cost requests.
High, 1920x1080 uncapped, Clear, 3 rounds alternated, 300 frames. Laptop GTX 1060 Max-Q. Spec q155b.job. No unsupported
shaders, no NaN lines. Yaw 0 at every spot (most requests gave none).

| spot | requests it stands for | A GPU | B GPU | B vs A |
|---|---|---|---|---|
| forest 400,2800 | #578 bark, #583 furrows, #604 leaves plume, #576 roots, #630 river leaves | 19.97 | 22.80 (1 clean round) | **+2.83 FAIL** |
| village 2972,-885 | #580/#582 fields and crops, #565/#571 plumes, #573 wood, #569 iron kit, #599 stone courses | 19.00 | 22.35 | **+3.35 FAIL** (CPU 63.8 -> 80.7 ms) |
| cave mouth -3132,1039 | #553/#563 collars, #572 chip, #577 collar foot, #586 mouth detail, #600/#620 mouth patch | 17.27 | 17.80 | +0.53 |
| geyser -2427,2450 | #565 steam/smoke | 20.47 | 20.35 | −0.12 |
| volcano -891,-2021 | #571 sparks, #601 lava | 19.30 | 17.57 | −1.73 |
| caustics -2427.6,-904.3 (11:00) | #647 caustics | 27.20 | 25.23 | −1.97 |
| fall 44 | #662 fall foot, #659 flanks | 24.03 | 20.95 | −3.08 |
| bend -1268,637 | #614 overhangs, #626 point bars | 26.65 | 23.03 | −3.62 |
| river mist -3612,-190 (6:30) | #627 mist | 27.60 | 22.83 | −4.77 |
| lake -1727,-1004 | #610/#611 foam | 32.23 | 25.10 | −7.13 |
| rapid -1048,-1521 | #608 spray, #610 foam, #613, #615, #616 | stalled every round (29 in its one bracketed round) | 22.07 | B lower |
| bank -1170,3570 | #653 caustic soften, #655 shore blend | every round had a frame over 5 s (28-41) | 20.95 | B lower |

- These are whole-range totals. The river layout and banks changed a lot between the two builds, so at the river spots B isn't
  showing the same picture. "B lower" there means the sum of everything at that spot costs nothing on this card, not that each PR
  is free.
- Forest and village need a split. Next: bisect main between 814a4da6 and 9f792c3c at those two spots, starting from the
  midpoint.
- Island bake (one -freshisland start per arm): A 53.4 s, B 60.2 s (+6.8 s, one sample). World ready 61.2 / 69.3 s.
- In both arms, most views have a ~500 ms frame pair (1 s apart, every 4-5 s); that's where the 1.9 fps lows come from. It's not
  the laptop (the 11-15 build 3eeb72d at its old town view still runs 22-30 ms worst frames) and not the freeze sampler (same
  frames with it off). It's view-dependent and was already in some 11-15 builds at towns (and q130's 3b19271 at High forest).
  q156 (a Profiler capture on 9f792c3c at the forest, frames over 300 ms analysed): in nearly every one, the main thread waits
  250-520 ms in `DXGI.WaitOnSwapChain`, so the GPU is taking half a second on those frames. It's not CPU work (CliffKitSystem,
  StoneColossi and ColossusWalker top some of them at 100-375 ms, but only in the first 15 s after the world loads). VRAM isn't
  full (6 GB card, Unity reports about 850 MB used). Naming the GPU work needs a GPU capture (RenderDoc or PIX) on a frame pair.
  Those are hard to catch on this laptop; the main PC may be better for it. Until then, 1% lows on this laptop at High mostly
  measure this stall. Use the mean GPU ms.
- Bisect step 1 (q157) is running: main e96da9d7 (#609, the midpoint) against both ends, at the forest and the village.
## Profiler note 11-19: main feb40161 won't build on the laptop: Terrain Surface and Water crash FXC after ~30 min each

The laptop's player build of main feb40161 (#696) timed out at 90 min. Its log:
- Punchy/Terrain Surface, ForwardLit fragment: 1801 s wall, 14,382 s CPU for 24 variants (about 10 CPU-minutes a variant),
  with 21 "Lost connection with shader compiler process. Suspected crash in FXC" errors.
- Punchy/Water, ForwardLit fragment: 1840 s wall, 14,402 s CPU for 24 variants, 24 FXC crashes. Cave ForwardLit: 4 crashes.
- Memory wasn't the limit: 23 GB of 32 free afterwards.
- For scale: on 11-19, Job 86's B build (render/cobble-depth, main 14a8de92 plus R-28) compiled Terrain Surface ForwardLit
  fragment in 1571 s (12,124 s CPU) with no crash. Water wasn't recompiled in any other build tonight (cache hits), so I have no
  earlier Water time.

A finished build would have shipped without terrain and water (as Job 86's q128b did, 11-16). If the main PC's builds take as
long, every fresh build costs over an hour in these two passes. Shader changes since #676 (the last shelf build, 9f792c3c):
TerrainSurface.shader +45 lines, Water.shader 4, Materials/Bark, Moss (new), Tile, Flora, LandmarkEffects/Plume. I can't say
which pass grew the most; a per-PR compile time would need an editor on each commit.

For the laptop: crashed variants may be left in the shader cache (job 86, q128c), so the next laptop build of a commit with
these shaders may need its sources rehashed. For now the triage (q155b) uses the main PC's shelf build of 9f792c3c (#676).
## Job 111 (R-35 r3 #333): cloud pick E, PASS: E costs nothing measurable (−0.10 to +0.32 ms GPU against the fixed-metre fade, no consistent sign)

render/cloud-e 25fbc044, built as bench-only eb93ff7 (one unused constant per program block in Sky, CloudsLowRes,
SunkenTemple and Colossus, so the shader cache couldn't serve the broken compile again; see below). Arms: base; E off
(`-skyoff 65536`, edge fade in fixed metres as before E); clouds off (`-skyoff 3`); and main 814a4da6 (the merge-base).
1920x1080 uncapped, noon, 3 rounds rotated, 300 frames, at job 79's peak (-3460,2425, facing west). Laptop GTX 1060 Max-Q.
Spec q151c.job. All four shaders compiled this time, and no game logged an unsupported shader.

GPU ms, mean of 3 rounds (rounds with a frame over 5 s left out, which happened in every arm):

| view | preset | base | E off (65536) | clouds off (3) | main | E vs fixed metres | cloud share |
|---|---|---|---|---|---|---|---|
| clear | Medium | 10.13 | 10.17 | 10.27 | 10.23 | −0.03 | −0.13 |
| overcast | Medium | 10.73 | 10.63 | 10.60 | 10.85 | +0.10 | +0.13 |
| cumulus (PartlyCloudy, 20° up) | Medium | 10.83 | 10.63 | 10.95 | 10.63 | +0.20 | −0.12 |
| clear | Ultra | 14.87 | 14.70 | 14.85 | 14.80 | +0.17 | +0.02 |
| overcast | Ultra | 14.90 | 15.00 | 15.10 | 14.93 | −0.10 | −0.20 |
| cumulus | Ultra | 15.17 | 14.85 | 14.90 | 15.43 | +0.32 | +0.27 |

("E vs fixed metres" = base minus the 65536 arm, so positive means E costs more.)
- E: within ±0.32 ms of the fixed-metre fade in every view and preset, with no consistent sign. At fov 60, as expected, it's 0
  within noise.
- Cloud share (base minus clouds off): −0.20 to +0.27 ms, within noise. Job 79 found 0.0-0.4 ms at Medium and up to 0.8 at Ultra
  at this peak, so it's small enough that this laptop can't separate it from noise.
- Main vs base (#494's fades plus E): −0.27 to +0.12 ms, nothing measurable.

**Build notes.** q151 and q151b both shipped the branch without the Sky and CloudsLowRes shaders, logging "Couldn't open include
file 'LowResEffect.hlsl'" (and the same for Materials/*.hlsl in SunkenTemple and Colossus). q151b's log shows those passes
"Local cache hits 1, compiled 0 variants": the compile results, errors included, had been cached by the build that hung on
11-18. With rehashed sources they compiled clean, so this wasn't the branch's fault. Any other bench build of 25fbc044 on this
laptop will hit the same cached error unless its sources are rehashed.
## Job 86 (R-28 r2, #312): cobble bevel parallax, FAIL at the Medium desert square (+0.83 ms GPU); paving and High within +0.07

render/cobble-depth e098ea4d (B) vs main 14a8de92 (A), each with the local WaterTruth guard (bench-only 92a4630 / 6528244, so
the A/B diff is only R-28). Both builds compiled the terrain shader with no FXC crash. 1920x1080 uncapped, noon, Clear,
3 rounds alternated, 300 frames. Laptop GTX 1060 Max-Q: whole-frame GPU only (no terrain pass split). Spec q150b.job.

| view | gfx | A GPU by round | B GPU by round | A | B | B vs A |
|---|---|---|---|---|---|---|
| desert square -342,560 | Medium | 14.0, 14.0, 14.1 | 14.9, 14.8, 14.9 | 14.03 | 14.87 | **+0.83 FAIL** |
| paving 80,-352 | Medium | 13.2, 13.1, 13.1 | 13.1, 13.0, 13.5 | 13.13 | 13.20 | +0.07 |
| desert square | High | 20.7, 20.3, 20.0 | 20.2, 20.6, 20.4 | 20.33 | 20.40 | +0.07 |
| paving | High | 18.5, 18.5, 18.9 | 18.6, 18.6, 18.9 | 18.63 | 18.70 | +0.07 |

- The Medium desert cost isn't noise: every B round is 0.7-0.9 ms over every A round. At that view B's CPU frame time is also
  up, 21.6 -> 25.4 ms, and its median frame 16.2 -> 16.9 ms.
- The bar is +0.1 ms terrain GPU at Medium. The paving view is at the bar (+0.07 whole-frame); the desert square is 8x over.
- High (3 steps) shows no cost at either view, though Medium (2 steps) does. I don't know why; one guess is that High's
  frame is bound by something else at the desert square, which hides the terrain cost. A Medium run with the terrain pass
  isolated (on a PC with pass timing) would settle it.
- Not measured: terrain mesh memory (the logs have no mesh-size line).
## Request W-153 row 3 tail (world, #301): fall shoulder carve, no measurable cost

world/fall-walls 5a9f5f61 (B) vs origin/main 8b97c7c3 (A). Both arms carry the local WaterTruth guard (bench-only commits
6bb5f7c / d832b0f). High, 1920x1080 uncapped, noon, Clear, 3 rounds alternated, at -3226,3042 near the fall at -3226,3102.
Laptop GTX 1060 Max-Q. Spec q154.job.

- Island bake (one fresh `-freshisland` start per arm): A 48.7 s, B 48.2 s. World ready at 76.3 s / 77.5 s.
- Terrain chunk build (world-ready line; main ms sum / worst frame / worker ms in flight, 864 items):
  - chunks start: A 9-11 / 3 / 17.9-18.9 k; B 10-19 / 3-11 / 17.9-18.8 k (fresh: A 18.9 k, B 20.5 k).
  - chunks apply: A 52-59 / 24-31; B 57-63 / 30-39.
  - B's round 2 was its slowest run on every measure; the other two B rounds match A.
- GPU at the fall: A 18.23 ms (18.1, 18.4, 18.2), B 18.4 ms (one clean round; the other two each had one frame over 5 s,
  which also happened in other jobs tonight). +0.17 ms, inside the High bar.
## Request W-153 row 4 (world, #301): deep-lake water, B +0.6 ms GPU against one clean A round; patch build unchanged

world/river-lakes 8d1e9937 (B; the tip 50065032 breaks player builds) vs world/river-curtain 7a9af48e (A). High, 1920x1080
uncapped, noon, Clear, 3 rounds alternated, standing at -2900,2650 facing the lake at -2990,2734 (yaw 313; the player ends
up at y 103, the ground there). Laptop GTX 1060 Max-Q. Spec q153.job.

| arm | GPU ms by round | mean GPU | median frame | CPU | 1% low fps |
|---|---|---|---|---|---|
| A | (17.1), 25.1, stalled | **25.1** | 33.7 | 39.2 | 3.8 |
| B | 25.9, 25.5, 25.8 | **25.73** | 34.3 | 41.7 | 2.1 |

- GPU: B is +0.63 ms over A, but A has only one clean round. A's round 1 froze for 63.7 s once (at 146.6 s, standing still),
  and round 3 stalled twice (the log went quiet for 150 s; the first try also had a 4.0 s frame). B's three rounds agree
  within 0.4 ms, so B's own number is firm; the difference is not.
- Water patch build (world-ready stage line, WaterPatchSystem main ms sum / worst frame): A 38-42 / 10-11, B 39-41 / 10-11.
  The extra deep-lake patches don't show up in the build time.
- Both arms are slow at this view (25 ms GPU, about 226 frames over the slow mark in 300). That isn't the lakes; both arms have it.
- A's freezes look like the 56-57 s freezes the 0003a19 build had in R-42. B didn't freeze in either job. I haven't looked into the cause.
## Job 111 (R-35 r3 #333): cloud E, NO RESULT: the branch build drew no sky or clouds; rebuilding (q151b)

q151 ran all 72 games (render/cloud-e 25fbc044 base / E `-skyoff 65536` / off `-skyoff 3`, and main 814a4da6; Medium and
Ultra; clear, overcast and cumulus at the -3460,2425 peak). Every branch game logged `Shader Punchy/Sky shader is not supported`
and `Hidden/Punchy/CloudsLowRes ... not supported`, so base, E and off all ran without sky or clouds and came out equal
(within ±0.3 ms everywhere). Main's 18 games had no such error.

Not the branch's fault, as far as I can tell. The 25fbc04 player build logged `Couldn't open include file 'LowResEffect.hlsl'`
(Sky.shader:21, CloudsLowRes.shader:18), 'Materials/Stone.hlsl' (SunkenTemple.shader:46) and 'Materials/Library.hlsl'
(Colossus.shader:48), but all three files are in 25fbc044. No other build tonight (e098ea4, adc5830, 0003a19, 814a4da,
8d1e993) logged that error, and those commits have the same files. The tree wasn't switched during this build (checked the
reflog). Most likely the Library was left stale by the earlier build that hung. If SunkenTemple or Colossus look wrong in
any other test of 25fbc044, this is why.

Main's numbers for reference (GPU ms, mean of 3): Medium clear 10.17, overcast 10.70, cumulus 10.83; Ultra clear 14.60,
overcast 14.83, cumulus 15.30. Several Ultra rounds, in every arm, had one frame over 5 s and were dropped from the means.

Requeued as q151b: same spec, a fresh build of 25fbc04 into a new folder (the broken one is kept). It refuses to run the games
if the build logs an include error again. It runs after Job 86 (q150b).
## Profiler note 11-19: two lost builds were the profiler's own dry runs (job.sh trap), now requeued

Job 111's first retry build (25fbc044, 22:54) hung 90 min on "Could not read file Assets/Tests/PlayMode/Punchy.Tests.PlayMode.asmdef",
and Job 86's q150b (92a4630, 02:40) failed with CS0234/CS1061 in BenchmarkRoute.cs (FireSystem, TerrainSource.Settlements,
ShadowCastDistance "missing"). Neither is the branches' fault. `job.sh`'s EXIT trap checks out the home branch in the build
tree, and it also fires for `DRY=1` spec checks; the profiler dry-ran new specs at 22:56 and 02:42, which switched the tree to
an October branch while Unity was compiling (the checkout reflog shows both switches mid-build). Fix: the trap skips the
checkout under DRY; a waiting chain applies it after q154, when no job.sh is running. Job 111 is rebuilding now (q151, since
02:44, undisturbed); Job 86 (q150b) is requeued after q154. The WaterTruth break on main (50065032) is separate and real.
## Request R-42 (render-2): shore foam water GPU, PASS (no cost)

Merged #552 adc5830a (B) vs its first parent 0003a193 (A). Standing at the beach -4038,1.75,1077 facing west to the sea
(the request gave no yaw), noon, Clear, 1920x1080 uncapped, 3 rounds alternated. Laptop GTX 1060 Max-Q. Spec q152.job.

| gfx | A GPU by round | B GPU by round | A mean | B mean | B vs A |
|---|---|---|---|---|---|
| Medium | 18.9, (19.2), 19.3 | 19.1, 19.5, 18.3 | 19.10 | 18.97 | **-0.13 PASS** (budget +0.1) |
| High | 22.5, 22.7, 30.7 | 23.1, 22.9, 22.6 | 25.30 | 22.87 | -2.43 (A r3 stalled); clean rounds A 22.6 vs B 22.9, +0.3 |

- Medium is within noise: rounds overlap (18.3-19.5), so the constants-only change costs nothing measurable.
- High: A's third round had a stall and reads 30.7 ms; without it A is 22.6 and B 22.9 (+0.3, inside the rounds' spread).
- **Stalls on A, not B:** three of A's six games (0003a193, main before #552) froze for 56.5-57.6 s while settling at the stop, about 9-10 s in (Medium r2 also has a 6.3 s frame). None of B's games did. Same spot, same flags, so this is either something fixed on main between the two commits or chance; it is worth a look if 0003a193-era builds are benched again. The 57 s frames are not in the Medium mean (the report drops rounds with a frame over 5 s) but High r3's is.
## Main fails player builds since 50065032 (W-153 row 6, 11-17): world lane, please guard (Job 86 q150 stopped)

`Assets/Game/Scripts/Terrain/Island/IslandV2.cs:593` calls `Punchy.Debugging.WaterTruth.Measure(source)`, but
`Assets/Game/Scripts/Debugging/WaterTruth.cs` is wrapped in `#if UNITY_EDITOR`, so every player build of main since
50065032 fails to compile:

    IslandV2.cs(593,33): error CS0234: The type or namespace name 'WaterTruth' does not exist in the namespace 'Punchy.Debugging'

Still on main at e3f2d6ee (#657). Job 86's q150 (B e098ea4d, A 14a8de92) stopped at the B build. Fix suggestion: wrap the two
lines (the `var truth = ...` and its `Debug.Log`) in `#if UNITY_EDITOR`, keeping the closing `}` of the `else` outside it.
For the bench I've made that change locally on both Job 86 arms (refs/bench/guard-e098ea4 = 92a4630, guard-14a8de9 =
6528244, not pushed) and queued them as q150b after q152. Any later bench of main or of a branch with main merged needs
the fix or the same local guard.
## Job 111 (R-35 r2 #333): cloud picks, BLOCKED: render/cloud-picks b7a1f7cc fails the player build (Burst BC1091). Job 109 is blocked by the same error.

The Profile build of b7a1f7cc failed after 81 min in the Burst step (q149.job, build-Profile-b7a1f7c.log):

    Burst error BC1091: External and internal calls are not allowed inside static constructors:
    UnityEngine.Shader.PropertyToID_Injected(ref UnityEngine.Bindings.ManagedSpanWrapper name)   (twice)

Cause: `Assets/Game/Scripts/Settings/DetailPolicy.cs:75-76` adds `static readonly int DetailId = Shader.PropertyToID("_PunchyDetail")`
and `ViewPpmId = Shader.PropertyToID("_PunchyViewPpm")` to `DetailPolicy`, a static class that Burst code calls
(`DetailPolicy.Current` is a SharedStatic read in jobs; Within / Crossfade / Tier run in Burst). Those fields give the class a
static constructor that calls into the engine, so Burst can't compile any Burst method that touches DetailPolicy. The lines
come from 329aebad (WIP R-23 r4) and are on render/one-surface-5 9701f8a3 too, so **Job 109 (one-surface-5) won't build either**.
An editor Play session doesn't show it (Burst compiles lazily there and falls back to Mono); only the player build fails.

Suggested fix for render-2: move the two ids and PushShaderView into a separate non-Burst class (for example a nested
`static class ShaderView` or a new `DetailShaderGlobals`), or set them in InitShaderView instead of a field initialiser
(`static int DetailId;` and `DetailId = Shader.PropertyToID(...)` inside the method), so DetailPolicy has no static constructor.
I haven't tested either change. When a fixed commit is pushed, I'll rerun q149 (Job 111) and spec Job 109.
## Job 108 (#302): wider plume reach, PASS (GPU); sparkle NaN 0

render/plume-reach 170f46a3 (B) vs main 2b6ef9e3 (A). 1920x1080 uncapped, Clear, 3 rounds alternated. Views: peak = summit
-3460,2425 yaw 150 (volcano in sight), noon; plumeN -891,-421 yaw 180 and plumeS -891,-1171 yaw 180 at 19.5; ground =
`-place meadow` (control). Laptop GTX 1060 Max-Q. Spec q148.job.

| gfx | view | A GPU | B GPU | B vs A | A / B CPU (whole frame) |
|---|---|---|---|---|---|
| Medium | peak | 14.97 | 15.07 | +0.10 | 17.7 / 17.7 |
| Medium | plumeN | 17.03 | 17.00 | -0.03 | 20.2 / 20.2 |
| Medium | plumeS | 16.47 | 16.23 | -0.23 | 19.7 / 19.8 |
| Medium | ground | 14.97 | 15.23 | +0.27 | 22.1 / 23.5 |
| High | peak | 21.53 | 21.93 | +0.40 | 52.4 / 50.9 |
| High | plumeN | 23.43 | 23.83 | +0.40 | 47.1 / 47.4 |
| High | plumeS | 22.23 | 22.20 | -0.03 | 37.3 / 39.3 |
| High | ground | 24.17 | 25.00 | +0.83 | 161.8 / 162.5 |

- **GPU passes** at (a) and (b) on both presets: everything is within +0.4 ms, under the 0.5 ms bar. The peak and plumeN at High (+0.4) are the views where far plumes are added, so that is about what the extra plumes cost there.
- **CPU:** whole-frame CPU is level at Medium. At High, plumeS is +2.0 ms and the peak -1.5 ms; the High views are noisy (CPU means 37-52 ms with spikes), so that is not a clear change in either direction. LandmarkEffectSystem's gather on its own was not timed (no Profiler pass in this job), so the card's 0.2 ms CPU bar is not checked. If it's wanted, one Profiler capture per arm at the High peak would give it.
- **Control (ground) at High: +0.83 ms**, but both arms have one off round (A 25.6, B 26.6) and the meadow has no plume in sight; Medium ground is +0.27. Same High-ground noise as Jobs 107 and 114, not a plume cost.
- **Sparkle probe (rule 24):** B, High, plumeS at 19.5, 360 frames from 3 s: 203 frames read, **creature marked 0, other bad 0 (no NaN)**. The probe reports "hot 4255" (bright pixels, not NaN; plumes at dusk are bright) and "segments odd 258, first not unit #19 pos 0,0,0 len 0", which is a zero-length segment, so worth a glance from render but not a NaN.
## Job 107 (R-22 row 1, #298): whole-island far mesh, FAIL on the flights (ground and summit pass, except High ground)

render/far-island 3d03c3cb, one Profile build: B as is, A `-farisland 0`. 1920x1080 uncapped, noon Clear, 3 rounds alternated.
Views: ground = `-place meadow`; peak = summit -3460,2425 looking west; fly300 / fly1000 = `-benchline -1460,2425 -> -3460,2425`
at 60 m/s, 300 m and 1000 m up, `-hitchms 33`. Laptop GTX 1060 Max-Q. Spec q147.job.

| gfx | view | A GPU mean | B GPU mean | B vs A | bar | verdict | A / B CPU |
|---|---|---|---|---|---|---|---|
| Medium | ground | 16.77 | 16.97 | +0.20 | 0.5 | PASS | 27.9 / 28.6 |
| Medium | peak | 10.57 | 10.70 | +0.13 | 1.5 | PASS | 16.1 / 16.3 |
| Medium | fly300 | 10.63 | 14.43 | **+3.80** | 1.5 | FAIL | 26.0 / 31.4 |
| Medium | fly1000 | 7.33 | 12.77 | **+5.43** | 1.5 | FAIL | 20.6 / 24.2 |
| High | ground | 28.50 | 29.37 | +0.87 | 0.5 | FAIL (noisy) | 162 / 152 |
| High | peak | 15.37 | 14.53 | -0.83 | 1.5 | PASS | 35.6 / 36.1 |
| High | fly300 | 24.33 | 27.77 | **+3.43** | 1.5 | FAIL | 71 / 90 |
| High | fly1000 | 21.77 | 26.50 | **+4.73** | 1.5 | FAIL | 62 / 81 |

- **The flights fail at both presets by 2-4x the bar.** Every round agrees: Medium fly1000 A 6.9-7.7 ms, B 12.6-13.0 ms. That is the whole-island mesh plus the pushed-out far plane (shadow cascades stretch with it) costing about 4-5 ms GPU from the air. CPU is also up 4-6 ms (Medium) and 18-19 ms (High) on the flights.
- **New multi-second frames on High fly1000 B:** 3830 ms at -2089,1124,2425 (round 1) and 4895 + 2815 ms around -2046 / -1597 (round 2). A's worst on the same route is 722-736 ms. High fly300 B has one 1044 ms frame (A's worst 758 ms). This breaks "no new hitch over 2x median". Medium flights: B's worst 515-554 ms vs A 245-547 ms, and B has about 20 more frames over 33 ms.
- Ground: Medium passes. High +0.87 ms, but A's rounds spread 27.4-30.0 and B's 28.1-31.1; B's worst frame (557 ms) is below A's (677 ms). A rerun would likely land inside 0.5 ms.
- Summit (the card's main view): passes at both presets; High B is 0.8 ms cheaper (the far mesh may stand in for more expensive far ground).
- Island bake/build time at load: no change (island ready 8.3-9.7 s in both arms).
- The fly1000 screenshots show only fog and sky in both arms (the camera looks level at 1000 m), so they can't show the far mesh. A downward pitch would make the shot useful.
- Main is on neither arm (A is this branch with the flag off); world/far-lite (job 56) is not merged.
- Ask for the render lane: the air cost and the multi-second frames on High flights need a look before merge. A Profiler capture of a High fly1000 B round would show whether the long frames are mesh build or shadow.
## Job 106 (fauna #24 phase 2 row 2): dungeon creatures by nearness, MIXED (temple PASS; walk-in fails on one round; no load saving)

fauna/dungeon-spawns ba6a6c90 (B: eca2aaec with main merged) vs its merge-base main 53cc5e36 (A). High, 1920x1080, uncapped,
noon Clear, `-host`, 3 rounds alternated. Laptop GTX 1060 Max-Q. Spec q146.job.

| view | A GPU by round | A mean | B GPU by round | B mean | B vs A | A CPU | B CPU |
|---|---|---|---|---|---|---|---|
| start (60 s at island start) | 25.7, 25.3, 26.8 | 25.93 | 25.9, 26.6, 26.7 | 26.40 | +0.47 | 42.8 | 47.2 |
| temple (chest 1, 3512,19,368) | 29.1, 22.1, 24.1 | 25.10 | 24.3, 25.4, 25.4 | 25.03 | **-0.07 PASS** | 47.9 | 43.5 |
| walkin (200 m west to chest) | 20.9, 20.6, 23.4 | 21.63 | 21.1, 26.3, 21.5 | 22.97 | +1.33 | 35.9 | 40.4 |

- **Temple (the card's +0.5 ms bar): passes**, -0.07 ms GPU and 4 ms less CPU mean. A's rounds spread 22-29 ms, so treat the CPU gain as noise.
- **Walk-in: +1.33 ms comes from one B round** (26.3 ms; that game streamed 987 chunks against 882 for the others). B's other two rounds match A (21.1 and 21.5 vs 20.6-23.4). I'd call it noise, but it is not a clean pass.
- **Worst walk frame (spawn burst):** A 663 / 671 / 815 ms, B 791 / 652 / 660 ms. Same range. The walk starts where the game loads, so these worst frames are load frames in both arms, not a spawn burst. The bench can't separate a 2 ms spawn cost from them. A walk that starts after a settle, or a `[dungeon]` spawn-timing line, would.
- **No load saving.** The card expected world ready and the start view to get cheaper. World ready, rounds 2-3 (round 1 rebuilt caches): A 41.0 / 45.1 s, B 43.0 / 45.0 s. In both arms, DungeonSpawnSystem still has one frame of about 0.7-1.15 s on ClientWorld (A 1006 / 973 / 729 ms, B 1153 / 938 / 984 ms) plus about 0.3 s on ServerWorld. Both arms log the same dungeon socket and loot lines (creatures 10, chests 11, hash 0x24b8f93f). Either the load frame is mostly sockets, chests and decor rather than creatures, or the branch still spawns at load. Fauna lane: please check which one.
- **Live creature count after 60 s:** neither build logs a census line, so I couldn't record it. A `[fauna]` live-entity count at the end of `-benchlong` would give it next time.
- Start view: B +0.47 ms GPU and +4 ms CPU; within the 0.5 ms bar but the wrong direction for "fewer live creatures".
## Job 114 (R-31 row 2, #325): grass today / e / f, DONE (report only)

render/grass-fields@14f86b6d, one build, arms by `-grassproto` (today = no flag). `-place meadow -benchstops here`, noon, Clear,
1920x1080 uncapped, 3 rounds per arm, interleaved. Laptop GTX 1060 Max-Q.

| gfx | arm | GPU ms by round | mean GPU | vs today | median frame | 1% low |
|---|---|---|---|---|---|---|
| Medium | today | 15.6, 15.5, 15.5 | **15.53** | | 18.0 | 3.2 |
| Medium | e | 17.9, 17.5, 17.4 | **17.60** | **+2.07** | 20.3 | 3.0 |
| Medium | f | 19.4, 19.1, 19.0 | **19.17** | **+3.63** | 23.3 | 2.4 |
| High | today | 26.8, 24.8, 25.1 | **25.57** | | 46 (r1 161) | 1.5 |
| High | e | 27.2, 28.6, 27.0 | **27.60** | **+2.03** | 46.3 | 1.7 |
| High | f | 32.2, 29.3, 33.7 | **31.73** | **+6.17** | 50.7 | 1.8 |

- Medium is tight (rounds within 0.5 ms): e costs about 2.1 ms GPU, f about 3.6 ms. Both are far over a +0.3 ms Medium bar, if one applies.
- High: e about +2 ms, f about +6 ms (its rounds spread 29.3-33.7, so ±1.5 ms). f costs roughly three times e at High.
- CPU is the same in all arms (Medium 23-32 ms, High 160-180 ms mean, which is spikes in every arm, not grass). The High meadow view is CPU-bound and stutters in all three arms (median 46 ms, 1% low under 2 fps), so the GPU gap barely shows in frame time there.
- Screenshots (q145-shots): f is visibly denser and taller than today; the tree shadow and flowers read the same.
- Since the run, e has been dropped on the branch and f is the default, so the cost to weigh is f: **+3.6 ms Medium, +6 ms High** on this laptop. A cheaper Medium form (lower density or shorter draw distance) looks needed if Medium keeps a small budget.
## Job 99a High vantage, with the Profiler (6fe2835 = 6ce454c2 + guard = B vs b93adb1 = 84d7d574 + guard = A), 2026-11-17 (q139h.job): **the stall is the Job 96 mechanism, in both arms; B's delta is still not clean (two heavy rounds of three)**
High, 1920x1080, uncapped, noon Clear, summit vantage (-2496,294,960, yaw 55), -hitchms 100, 3 rounds alternated, then one Profiler run per arm analysed for every main frame over 100 ms.

| arm | GPU ms (rounds) | CPU ms (rounds) | frames over 100 ms (rounds) | stalls start |
|---|---|---|---|---|
| A | 16.8, 16.5, 16.6 | 37.5, 36.9, 40.1 | 38, 35, 38 | 66-67 s (r1: 104 s) |
| B | 19.3, 20.1, 16.9 | 80.5, 93.2, 37.2 | 51, 50, 33 | 63-67 s (r1: 112 s) |
| Profiler run A / B | 17.3 / 17.8 | 44.3 / 48.0 | 39 / 38 | 67.5 / 67.2 s |

- **Cause of the stalls (both arms, same shape):** in frames over 100 ms after 30 s, the main thread idles in WaitForJobGroupID (A 30.7 s in 72 frames, B 29.7 s in 67) under `JobHandle.Complete < CreatureRenderSystem` (400-480 ms each), while the workers run BuildChunkMeshJob (about 230 s of worker time across those frames in each arm; up to 3.0 s a frame). This is Job 96's mechanism: a burst of chunk meshing, here as the High view's far chunks stream in about 65 s after start, and CreatureRenderSystem completing its jobs in the same frame. Next come DXGI.WaitOnSwapChain (5.2 / 6.5 s), StoneColossi.Update (2.4 s in about 23 frames per arm) and ColossusWalker.Update (2.0 / 1.8 s).
- **Not the herd change:** the profiles of A and B match. B's rounds 1-2 ran heavy (CPU 80-93 ms, GPU +2.5-3.5 ms), but its round 3 matches A (16.9 vs 16.6 GPU, 37.2 vs 40.1 CPU), and so does its Profiler run (+0.5 GPU). The heavy rounds are B's first two launches, so something run-order dependent (cache, shader warm-up, streaming order) is possible; not resolved.
- **Verdict:** Job 99a's herds pass where the scene is clean (Medium both views, High dusk). The High vantage can't price them until the CreatureRenderSystem same-frame Complete (fauna, the c400 cull change) and the chunk-meshing bursts (world, see Job 96b) are fixed; worth a rerun then.
## W-174 r4a: ground holes' ScarpSet.Strip lookup (world/ground-holes 521ec1af = B vs its merge-base main d2ac9d1c = A), 2026-11-16 (q144.job): **GPU passes; the walk has about twice the frames over 30 ms; the town jump's world-ready is 3.4 s later**
Medium, 1920x1080, uncapped, noon Clear, 3 rounds alternated, each a fresh launch. Walk: Job 81's open-country line (3244,-922 to 3664,-988 at 6 m/s). Jump: townjump (800 m out, jumped into the biggest town). -hitchms 30.

| view | A GPU ms | B GPU ms | B vs A | A / B main thread ms | A / B frames over 30 ms (rounds) | A / B 1% low fps |
|---|---|---|---|---|---|---|
| walk | 13.23 | 12.97 | -0.27 PASS | 15.6 / 16.6 | 94, 157, 98 / 267, 187, 182 | 12.6 / 4.8 |
| jump | 15.30 | 15.10 | -0.20 PASS | 27.0 / 28.6 | 232, 223, 215 / 194, 189, 206 | 1.9 / 1.9 |

- **Walk:** B has about twice the frames over 30 ms. Most are small (median hitch 40 ms vs A's 37), plus one 3.07 s frame in B r3 at 3272,11,-926 (45.5 s; B's other worst frames are about 0.52 s, as are A's). Main thread +1.0 ms.
- **Jump:** B's world ready is later: 46.3 / 47.7 / 49.1 s vs A's 42.6 / 42.4 / 45.4 s (+3.4 s, about 8%). Main thread +1.6 ms; frames over 30 ms slightly fewer.
- **Bake:** B changes the island: a different cache file (island-v3-3478608b vs A's 7135352f), so the hole mask feeds the bake. The bake costs the same (B 54.2 s, A 53.4 s, both first launches); cache loads are 1.2-1.3 s in both.
- **Producers (cache loaded, walk):** caves rest-of-frame and caves stream match between the arms. The extra cost isn't in the logged producers, so it's likely the per-sample ScarpSet.Strip lookup in flora placement during streaming, which the start ledger doesn't split out.
- If world wants the 3 s frame and the walk's extra frames traced, a Profiler run on the walk can follow.
## Job 96b: #400 tunnel entry with the chunk-mesh budget (#509, main d2ac9d1c = B vs its parent 9533f61b = A), 2026-11-16 (q143.job): **WORSE with #509: more slow frames and lower fps; the worst stalls stay at 0.6-0.9 s, now from LandmarkEffectSystem and the colossi**
world/chunk-mesh-budget isn't on origin; it landed as #509, so this is #509 against the commit before it. q137b's route unchanged (20 m outside W-172's mouth, through the bore, 140 m at 6 m/s, noon Clear), Medium, 1920x1080, uncapped, -hitchms 33, 3 timed rounds alternated, then one Profiler run per arm analysed for every main frame over 33 ms.

| arm | avg fps (rounds) | frames over 33 ms (rounds) | worst frame ms (rounds) | main thread ms | GPU ms |
|---|---|---|---|---|---|
| A (9533f61b) | 26.3, 26.0, 17.9 | 70, 80, 84 | 639, 869, 712 | 31.3, 30.7, 40.9 | 16.17 |
| B (#509) | 17.6, 20.2, 16.6 | 125, 133, 113 | 786, 895, 808 | 43.6, 40.7, 45.1 | 17.60 |

- **What #509 does fix:** the job wait. In the Profiler runs' frames over 33 ms after load, BuildChunkMeshJob on the workers drops from a mean of 1300 ms a frame (max 19.9 s) to 400 ms (max 1.4 s). The main thread's wait for it (Idle < WaitForJobGroupID) drops from a mean of 159 ms (max 2.8 s) to 38 ms (max 0.23 s): 36.0 s of waiting in 99 frames becomes 10.6 s in 175 frames.
- **But it spreads the meshing over more frames:** more of them go over 33 ms, and the timed games are slower overall (B averages 18.1 fps against A's 23.4).
- **What sets the worst frames now (both arms):** main-thread self time in frames over 33 ms after load:

| main-thread work | A | B |
|---|---|---|
| LandmarkEffectSystem.Update | 3.5 s in 7 frames | 4.5 s in 8 frames (575-616 ms each) |
| StoneColossi.Update + ColossusWalker.Update | 5.3 s in about 40 frames | 4.6 s in about 42 frames (up to 343 ms) |
| CaveSystem.Update | 1.8 s in 66 frames | 1.7 s in 95 frames |
| DXGI.WaitOnSwapChain | 7.5 s | 5.8 s |

- **Context:** A is already far better than Job 96's v0.16.0 (26 fps vs 4.6-8.5 fps on the same route), so most of #400 was fixed before #509.
- **Owners:** world (#509: the budget trades a few long stalls for many medium frames; a time budget per frame rather than a batch count may work better), ambience (LandmarkEffectSystem.Update: 0.6 s spikes on the main thread at the tunnel), and fauna (StoneColossi/ColossusWalker: up to 0.34 s a frame; the separate c400 cull change wasn't in either arm).
## Job 86: R-28 row 2 cobble parallax (render/cobble-depth ce3ff5a7), 2026-11-16 (q128e.job): **BLOCKED: FXC crashes compiling the branch's terrain shader, every time it compiles fresh**
q128e built ce3ff5a7 plus one unused constant in TerrainSurface.shader's ForwardLit pass (bench-only local commit 5317827, not pushed). The constant changes the shader's source hash, so no cached variant could be reused; earlier rebuilds (q128c, q128d) had quietly reused the variants left by the first crash.
- **Result:** "Punchy/Terrain Surface" compiled for the first time since q128b, and FXC crashed 15 times: `Compile Punchy/Terrain Surface - ForwardLit, Fragment Program: Lost connection with shader compiler process. Suspected crash in FXC` (d3d11; 24 fragment variants after stripping; Unity restarts the compiler and retries, then gives up on the shader). The build reports Succeeded but ships without the terrain pass, as q128b did (flat blue ground). The guard stopped the job before any timed game.
- **So the crash is in the branch's shader, not the bench.** The other FXC lines in the log are the usual "potentially uninitialized variable" warnings (Sky.hlsl, Creature.shader, WaterSwell.hlsl ...), also on main.
- **Likely place (owner to confirm):** the new paving parallax in the ForwardLit fragment, a `[loop] for (i = 1; i <= 8; i++)` with an `[unroll]` inner loop. Common FXC triggers are texture samples with implicit derivatives inside a dynamic loop, and unrolls that grow too large (not verified here). Things to try: `SampleGrad`/`SampleLevel` inside the loop, or `[unroll]` the outer loop at a fixed count. The editor should show it on a reimport of TerrainSurface.shader after a source change (untested here).
- No numbers until a build compiles the terrain cleanly. The bench spec (q128e) is ready to rerun as soon as the branch moves.
## Job 99a: fauna #428-#431 far herds and one population (6ce454c2 = B vs 84d7d574 = A), 2026-11-16 (q139g.job): **PASS at Medium and High dusk; High vantage UNRELIABLE (stalls in both arms), rerun with the Profiler chained (q139h.job)**
Both arms built with the TestHooks.Options.cs guard (bench-only local commits 6fe2835 / b93adb1). Profile builds, 1920x1080, uncapped, Clear, 3 rounds, arms alternated. Views: job 81's summit vantage (-2496,294,960, yaw 55, noon; the card's grassland vantage isn't located) and town 73 at 19:12 from 100 m south.

| view | preset | A GPU ms | B GPU ms | B vs A | bar | A / B CPU ms |
|---|---|---|---|---|---|---|
| vantage | Medium | 11.47 | 11.57 | +0.10 | +0.3 PASS | 16.7 / 17.1 |
| dusk | Medium | 13.63 | 13.57 | -0.07 | +0.3 PASS | 17.2 / 17.73 |
| dusk | High | 18.93 | 19.30 | +0.37 | +0.5 PASS | 25.0 / 25.9 |
| vantage | High | 17.07 (16.7, 17.2, 17.3) | 19.57 (17.4, 20.1, 21.2) | +2.50 | +0.5 **not trusted** | 59.9 / 88.8 |

- **High vantage stalls in both arms.** From about 62 s into each game, a run of 270-600 ms frames (39-56 frames over 33 ms per game). The main thread grows from round to round in both arms (A 28 -> 40 -> 58 ms, B 28 -> 77 -> 83 ms), and the frame count falls from about 560 to 170. B is worse in rounds 2-3, but A degrades too, so the +2.5 ms isn't a clean delta. Round 1 alone is +0.7 ms GPU, main thread level (27.8 vs 28.1 ms). At Medium the same view is clean in both arms.
- **Bake:** both builds missed the island cache on their warm launch (B 41.4 s, A 44.0 s), so the bench cache didn't hold either island; nothing timed was a bake.
- **[herds] (B only, a new log line):** 1127 herds, 4264 animals, 5500 spots from 41 herding entries (36x36 cells, 2110 ms); most AshCrab 325, AshCrab 157, Deer 67, MountainGoat 65, BoneStag 37, BoneHound 34. The 2.1 s is a load-time cost.
- **Next:** q139h.job, chained last: the High vantage alone, 3 rounds alternated plus one Profiler run per arm analysed for every main frame over 100 ms. It will show whether the 62 s stall is herds, streaming or something on the machine.
## Job 97: W-166 rows 2-3a wood grain (main fe23fc62 = B vs fe23fc62^1 5e59c65 = A, #426), 2026-11-16 (q138g.job): **FAIL at Medium across the town (+0.43 ms); the rest pass**
Both arms built with the TestHooks.Options.cs guard (bench-only local commits f69d867 / c14a674; main #420-#436 can't build a player without it). Profile builds, 1920x1080, uncapped, noon Clear, 3 rounds, arms alternated. Town 73 from the south, yaw 0: near = 15 m out (2972,-900), across = 80 m out (2972,-965); the card's gate isn't located.

| view | preset | A GPU ms (rounds) | B GPU ms (rounds) | B vs A | bar |
|---|---|---|---|---|---|
| near | Medium | 16.27 (16.6, 16.1, 16.1) | 16.47 (16.6, 16.4, 16.4) | +0.20 | +0.3 PASS |
| across | Medium | 15.80 (15.9, 15.8, 15.7) | 16.23 (16.4, 16.1, 16.2) | **+0.43** | +0.3 **FAIL** |
| near | High | 20.77 | 20.93 | +0.17 | +0.5 PASS |
| across | High | 20.00 | 20.13 | +0.13 | +0.5 PASS |

- The Medium-across fail is steady: every B round sits above every A round. The across view has the most built wood in frame (a plank house at left, fences, log piles and the town's stalls behind), so the grain path's per-pixel cost shows there. Near Medium is +0.20, under the bar.
- CPU main thread is level at Medium (18.8 / 18.9 ms across). At High, B's across CPU mean (27.77 vs 24.17) carries one stalled round (r2: 34 ms, 1% low 0.9 fps); the other two rounds match A.
- The shots are the same scene in both arms. The laptop's GPU pass timers read nothing, so the Flora draw isn't split; a RenderDoc frame could split it if the materials lane wants it.
- Suggestion for the owner: a Medium-and-down switch that skips the grain path, or its cheaper octave at distance, would likely clear the bar.
## Job 105: W-174 row 2 ground-edit profile cost (world/ground-edits 3c3b50b1 = B vs its merge-base main 2b6ef9e3 = A), 2026-11-16 (q142.job): **PASS, no frame or load cost**
Medium, 1920x1080, uncapped, noon Clear, 3 rounds, arms alternated, each game a fresh launch. Views: #403's cut (1116,42.7,1634, on the floor) and the dwarf mining camp (-1966,651), yaw 0.

| view | A GPU ms | B GPU ms | B vs A | A / B CPU ms | A / B 1% low fps |
|---|---|---|---|---|---|
| cut403 | 14.23 | 14.30 | +0.07 PASS | 19.73 / 19.80 | 20.5 / 16.1 |
| mine | 15.17 | 15.17 | +0.00 PASS | 20.27 / 19.90 | 15.8 / 23.5 |

- **Load:** both arms use the same island file (island-v3-3ad3dbbd), so the row-2 profile doesn't change the island hash. The first game (B r1) found no file and baked it in 54.2 s (world ready at 87 s). Every later game, A and B alike, loaded it in 1.15-1.37 s.
- **World ready, cache loaded:** cut403 B 30.8 / 31.3 s vs A 31.1 / 30.8 / 32.0 s; mine B 35.1 / 36.3 / 33.9 s vs A 35.0 / 34.4 / 36.2 s. Level, well within 5%. The producers (caves rest-of-frame, caves stream, chunks apply) match between the arms.
- 1% lows swing between rounds in both arms (4.9-30.6 fps), with no side ahead. The cut403 shot shows the cut face and its rim as #403 describes.
## Job 102: R-30 leaf looks (render/foliage-realism d86dc216 -leaftrial off/a/b/c; N = 9cec43a5, r1 without transmission), 2026-11-16 (q141.job): **(a) and (b) are not affordable at High; (c) costs +1.3-1.6 ms; transmission is free**
High, 1920x1080, uncapped, Clear, 3 rounds, arms alternated, inside the oak grove (-place OakGrove). Both builds carry the bench-only TestHooks.Options.cs guard (see Job 97). No rule-23 bar on the card; High's +1 ms is shown for scale.

| mode | noon GPU ms | vs off | 18:30 GPU ms | vs off | plants in view (k tris) | plant shadow lists (k tris) | noon 1% low fps | noon frames over budget |
|---|---|---|---|---|---|---|---|---|
| off | 18.87 | | 17.87 | | 5309 (1573) | 8229 (247) | 4.4 | 37.7 |
| a | 32.03 | **+13.17** | 31.43 | **+13.57** | 5189 (6406) | 8310 (519) | 2.4 | 316.7 |
| b (shells) | 26.73 | **+7.87** | 24.97 | **+7.10** | 5320 (3645) | 8217 (676) | 2.6 | 108.7 |
| c (rim) | 20.50 | **+1.63** | 19.20 | **+1.33** | 5384 (1586) | 8191 (247) | 3.5 | 50.0 |
| N (r1, no transmission) | 19.03 | +0.17 | 17.70 | -0.17 | 5302 (1572) | 8224 (247) | 4.2 | 39.3 |

- **(b) shells at High: no.** +7-8 ms on a 19 ms frame; its plants in view go from 1.57 M to 3.65 M triangles, and the shadow lists from 247 k to 676 k. (a) is worse: 6.4 M triangles, +13 ms.
- **(c) rim over off: +1.3-1.6 ms** with the same triangles, so the cost is all shading. That's over High's +1 ms; it needs trimming or a Medium/High switch.
- **Transmission (off on r2 vs N on r1): within noise**, -0.17 to +0.17 ms.
- CPU main thread follows the GPU (a/b wait on the GPU). The laptop's pass timers read nothing, so the shadow pass isn't split; the triangle counts show where it goes.
- **Backlit view not measured:** 18:30 on this seed is already dark in the grove (fireflies out, no sun on the leaves), so the transmission look can't be judged there. The R-22 forest vantage and a backlit heading still need a pose; an hour of about 17:00 would keep the sun up.
## Job 100: R-39 flames by screen size, darker nights (main d2dfcd1b = B vs d2dfcd1b^1 64eb479 = A), 2026-11-16 (q140.job): **PASS**
Both arms built with the TestHooks.Options.cs editor guard (bench-only local commits; main's player build fails without it, see Job 97). Profile builds, 1920x1080, uncapped, ABBA, 3 rounds, 22:00 Clear, the R-25 town (2972,-885).
Views: glide150 = 300 m line north into the town at 6 m/s, 150 m up; far600 = 600 m south of it, 150 m up, near-still.

| view | preset | A GPU ms | B GPU ms | B vs A | bar | A / B 1% low fps | A / B frames over 33 ms (sum of 3) |
|---|---|---|---|---|---|---|---|
| glide150 | Medium | 12.87 | 13.10 | +0.23 | +0.3 PASS | 17.0 / 17.9 | 70 / 63 |
| far600 | Medium | 12.90 | 12.63 | -0.27 | +0.3 PASS | 29.5 / 35.4 | |
| glide150 | High | 18.93 | 19.03 | +0.10 | +0.5 PASS | 4.4 / 3.6 | 327 / 343 |
| far600 | High | 19.10 | 19.30 | +0.20 | +0.5 PASS | 19.7 / 19.6 | |

- CPU main thread is level (Medium glide 17.2 / 17.37 ms, High 27.97 / 27.97). Hitches held: the glide's frames over 33 ms are the same in both arms (High's worst are 89-98 ms near 2972,-1180, the line's start, in both).
- Screenshots: the town's lights show as a glowing ring from 600 m in both arms. B's night reads darker and clearer (A has a lighter blue haze over the far ground); that's the intended R-39 look, not a bench difference.
## Job 86: third rebuild attempt, 2026-11-16 (q128d.job): **stopped before the games (its guard worked); the shader cache isn't Library/ShaderCache; q128e.job rehashes the shader**
- q128d moved Library/ShaderCache aside and rebuilt B (42 min). The log compiles only five built-in shaders (URP Lit, UI, Sprites) and none of the game's, TerrainSurface included. So the player build serves its variants from its own caches, not Library/ShaderCache. B would again have carried the variants from q128b's FXC crash, so before() stopped it, as designed. The old ShaderCache is back in place.
- **Next, q128e.job (chained last):** B = 5317827, a local bench-only commit (not pushed): ce3ff5a plus one unused `static const` in TerrainSurface.shader's ForwardLit pass. Its preprocessed source is new, so no cache can serve it. It must compile fresh, and if FXC really crashes on this shader, the crash will come back and say so.
- Updated note for anyone after an FXC crash: clearing Library/ShaderCache isn't enough for a player build. Change the shader's source, or rebuild in a fresh Library.

Cost: laptop total $947 (laptop session e163d8ab; 1 build, 0 games).
## Job 96 rerun: v0.16 tunnel entry along the bore (#400; v0.16.0 4e02a1b0), 2026-11-16 (q137b.job): **FAIL (41-62 frames over 33 ms per run, worst 460-514 ms); cause: main thread stalls in CreatureRenderSystem's JobHandle.Complete while terrain chunk meshing fills the workers**
**Setup:** Profile build of v0.16.0, Medium, 1920x1080, uncapped, 12:00, Clear. The route this time follows W-172's mouth (-2061,263.2,691): from 20 m outside it on the road, through it, past the card's point (-2089,732) and 70 m on to -2128.5,789.8. 140 m at 6 m/s, with only x/z carried (gravity sets y). 3 timed runs, then 1 Profiler run (BProfileTools, every main frame over 33 ms).

| game | avg fps | 1% low | median | worst | main thread | GPU | frames over 33 ms |
|---|---|---|---|---|---|---|---|
| r1 | 41.6 | 2.4 | 16.3 ms | 514 ms | 18.8 ms | 12.6 ms | 62 |
| r2 | 52.2 | 4.4 | 15.4 ms | 460 ms | 16.6 ms | 12.0 ms | 41 |
| r3 | 46.1 | 3.3 | 16.2 ms | 504 ms | 18.6 ms | 12.2 ms | 62 |
| Profiler | 40.9 | 5.4 | 20.3 ms | 242 ms | 24.1 ms | 13.1 ms | 26 at 50 ms+ |

- **This replaces q137's 4.6-8.5 fps.** That run went up the hill at yaw 45, not into the bore. Along the bore the median is fine (15-16 ms), but hitches run the whole way.
- **Where:** the first hitches (35-140 ms) come at the mouth (-2052..-2064, y 259-264, z 677-695). The worst (300-514 ms) come about 50 m past the card's point (-2112..-2120, y 282-285, z 765-777). There the player's y rises 25 m over 40 m. So past the card's point the bore climbs, or the route leaves it. **The route still isn't confirmed:** round 1's start shot shows an open snowy slope with a seat stump and no portal in view. A pose from inside the tunnel would settle it.
- **Cause (Profiler):** 22 of the 26 run frames over 50 ms have the same shape. The main thread sits 120-220 ms in `Idle < WaitForJobGroupID < JobHandle.Complete < CreatureRenderSystem` (Presentation group). In those frames the workers run 1.2-1.6 s of `BuildChunkMeshJob` (Burst), with SurfaceGlow FarScanJob (217 ms) in some.
  - The rest also wait on jobs. No GC, no managed spikes. FloraSystem.LateUpdate is under 16 ms.
  - CreatureRenderSystem.cs (v0.16) completes its cull chain (`culling.Complete()`, line ~340; `copied.Complete()`, ~260) the same frame it schedules it. The cull samples TerrainSource for every creature in a cave (A-22).
  - The capture can't tell which of two things happens. Either the cull's dependency includes the chunk meshing, or the cull simply queues behind hundreds of chunk-mesh batches on the laptop's few workers. Either way, a small, same-frame Complete pays for the terrain mesh burst near the tunnel.
- **Owning systems:**
  - Terrain streaming (world lane): BuildChunkMeshJob comes in bursts of 1.2-1.6 s of worker time per frame at the mouth and in the bore. It should be spread across frames or capped.
  - CreatureRenderSystem (fauna lane): don't Complete the cull in the same frame (rule: no same-frame Complete of heavy work). Use last frame's result, or complete late.
  - Either fix alone should remove most of the stall. A test: the same run with fauna culled off, or with the chunk mesh budget lowered, if either has a flag.
- Pass (no frame over 33 ms on entry): **FAIL.**

Cost: laptop total $947 (laptop session e163d8ab; 0 builds, 4 games, 1 analysis).
## Job 97 (and 99a, 100, 102): no player build, 2026-11-16 (q138.job): **main from #420 to just before #436 can't build a player; rerun on guarded local commits, chained**
- q138's build of fe23fc62 failed with `TestHooks.Options.cs(40,23): error CS0103: The name 'PersonaIndividual' does not exist`. The cause: TestHooks.Options.cs has no `#if UNITY_EDITOR` guard, but PersonaIndividual lives in the editor-only TestHooks.cs. That's the bug #436 (30bbb1c2) fixed. It was introduced with #420 (61588fae), so every main merge from #420 up to #436 fails a player build: 15 first-parent merges. So do branches cut from that range.
- It hits these chained jobs: 97 (fe23fc6/5e59c65), 99a (6ce454c/84d7d57; q139 is failing the same way now), 100 (d2dfcd1/64eb479) and 102 (render/foliage-realism d86dc21/9cec43a). Jobs 94, 105, 86 and 96 are outside the range.
- **Workaround:** each arm is now a local, bench-only commit: the named commit plus that 2-line guard (git commit-tree, kept in local refs/bench/guard-*, not pushed). Both arms get it, so the A/B diff is unchanged.

| job | B | A |
|---|---|---|
| 97 (q138g.job) | fe23fc6 -> f69d867 | 5e59c65 -> c14a674 |
| 99a (q139g.job) | 6ce454c -> 6fe2835 | 84d7d57 -> b93adb1 |
| 100 (q140.job) | d2dfcd1 -> 3b4dfac | 64eb479 -> b6c8b33 |
| 102 (q141.job) | d86dc21 -> 1ea8ed0 (off/a/b/c) | 9cec43a -> 211bbfd (N) |

- **New chain order:** 99a's failing q139, then 96 (q137b), 86 (q128d), 100, 102, 105, then 97 (q138g) and 99a (q139g).
- For any lane: a player build from that range needs #436's guard. The editor and tests aren't affected, which is why it went unnoticed.

Cost: laptop total $945 (laptop session e163d8ab; 1 failed build, 0 games).
## Job 94: W-170 row 1 lying-log bark along the grain (world/log-bark b1c2ab17 = B vs its merge-base 19bdb274 = A), 2026-11-16 (q135b.job): **PASS at every view (Medium worst +0.27 ms, High within noise)**
**Setup:** local builds of both (no FXC crash in either log), 1920x1080, uncapped, 12:00, Clear, arms alternated, 3 rounds. Views: 10 m south of the camp (`-benchspot -2894,-663,0`: seat log, woodpile and tent in frame, checked on B's shot) and 10 m south of the gravel bar (`-benchspot -2667,619,0`).

| view | A GPU | B GPU | **delta** | A CPU | B CPU |
|---|---|---|---|---|---|
| Medium camp | 15.17 | 15.43 | **+0.27 PASS** (bar +0.3) | 19.63 | 20.2 |
| Medium gravel bar | 15.73 | 15.73 | **+0.00 PASS** | 19.8 | 19.47 |
| High camp | 20.57 | 20.63 | **+0.07 PASS** (bar +1) | 25.43 | 24.43 |
| High gravel bar | 20.47 | 20.23 | **-0.23 PASS** | 23.63 | 23.77 |

- Rounds are steady: Medium camp is B 15.6/15.3/15.4 vs A 15.1/15.1/15.3. So the camp's +0.27 is probably real, if small: it's the view with the most log in frame. It sits just under the Medium bar.
- Hitches held: the 1% lows swing between games in both arms (6-33 fps, with no pattern by arm). Slow-frame counts are low except High camp A (22) and High gravel B (17.7). Each comes from a single game, in different arms.
- Whole-frame GPU only: the laptop's GPU pass timers read nothing, so the bark's own pass cost isn't split out.

Cost: laptop total $945 (laptop session e163d8ab; 2 builds, 24 games).
## Queue note 11-16 (profiler): Job 96 rerouted along the bore; Jobs 100, 102, 105 chained; pose asks for 101 and 102
- **Job 96:** W-172 row 4 gives the tunnel mouth at -2061,263.2,691, 50 m from the card's start. So the bore runs from the mouth toward the start at yaw 326; q137 went along yaw 45, up the hill. q137b.job is now the real entry: from 20 m outside the mouth, through it, past the card's point and 70 m on (140 m at 6 m/s; the game's gravity keeps the player on the floor). That's 3 timed runs, then the Profiler run for the cause. The q137 numbers stand as "a run over the hill", not the tunnel. If the bore turns within 70 m of the card's point, tell me its far portal.
- **Chain order now:** 94 (running), 97, 99a, 96 (q137b), 86 (q128d clean-cache rebuild), then 100 (q140.job), 102 (q141.job) and 105 (q142.job).
- **Order:** the queue says 103 runs before 100, but 103 still needs the Tundra Frostdeer herd's pose, so 100 goes first. Say if you want 103 moved up once it has a pose.
- **Job 100:** d2dfcd1b vs 64eb4790, over town 73 at 22:00. Views: the 150 m glide strip (300 m in to the centre at 6 m/s) and the town from 600 m out at 150 m up.
- **Job 102:** off/a/b/c on d86dc216, plus 9cec43a5 for transmission off. High, inside the oak grove (-place OakGrove) at noon and 18:30, with -benchflora for triangles. **Ask:** a pose for the R-22 forest vantage, and a backlit heading. The shadow pass can't be split on this laptop (its GPU pass timers read nothing).
- **Job 101: needs a pose.** No smithy or brick-chimney position is on record. Please give a spot 3-15 m from a smithy stack or brick chimney, with its yaw.
- **Job 105:** world/ground-edits 3c3b50b1, the row 2 work with main merged; the tip's W-176 WIP is left out. A is 2b6ef9e3, the merge-base. Views: #403's cut and the mining camp. Bake ms comes from the first game's cache miss; the load stages from each game's [start] line.
- **Job 104** (ShaderCache cleared per tree, import and variant counts) comes after these. It needs the editor on each tree, so I'll spec it separately.
## Job 86: cobble bevel parallax (render/cobble-depth ce3ff5a7 = B vs merge-base 5b953a34 = A), 2026-11-16 (q128c.job): **still INVALID, B's rebuild has no terrain either; cause found (a stale shader cache), clean rebuild q128d.job chained**
**What happened:** q128c rebuilt B to a fresh folder and its log shows no FXC crash, but B's screenshots again show flat blue ground with grass floating on it (A shows the desert sand). The reason: the rebuild compiled nothing. Its log has no `Compiling shader "Punchy/Terrain Surface"` lines at all. Unity took every TerrainSurface variant from Library/ShaderCache, i.e. the broken output left there by q128b's crashed FXC run. So B's numbers are again meaningless: GPU 8.07 vs 14.2 ms (Medium desert), 11.67 vs 17.17 (Medium town), 12.3 vs 22.43 (High desert), 15.9 vs 21.7 (High town). The 5-10 ms "gain" is just the missing terrain pass.

**Next:** q128d.job, at the end of the current chain (after q137b). The chain moves Library/ShaderCache and ShaderCache.db aside before the job, so B's build compiles every shader fresh, then puts the old cache back. Its before() stops the job unless the build log shows the terrain shader compiling with no FXC crash. I'll check the screenshots for terrain before reporting numbers. The replaced cache is kept in the results folder, not deleted.
- Correction to the q128b report: the `MicroFades` "potentially uninitialized variable" warning also appears in A's (main's) build, at TerrainSurface.shader(212), so it isn't from the cobble branch.
- **Note for everyone building on a PC that hit an FXC crash:** Unity can cache the crashed variants, and later builds reuse them without warning. If a build loses a pass after an FXC crash, clear Library/ShaderCache before rebuilding.

Cost: laptop total $942 (laptop session e163d8ab; 1 build, 24 games).
## Job 96: v0.16 tunnel entry (#400; v0.16.0 4e02a1b0), 2026-11-16 (q137.job): **FAIL, far worse than a hitch: 4.6-8.5 fps for the whole run, frames up to 5.5 s**; cause not yet profiled
**Setup:** Profile build of v0.16.0, 1920x1080, Medium, uncapped, 12:00, Clear. The card gives the start (`-goto -2089,259.3,732`) but no heading.
- I took the heading from `-benchface` at that point: the slope rises toward yaw 45. The ground there is 268.4, so the card's y = 259.3 is 9 m under the surface, i.e. in the bore or portal cut.
- The run: `-benchline -2089,732,-2004.1,816.9,6,-200`, 120 m at 6 m/s along yaw 45, holding the -goto height and carrying only x and z (the bench's swim mode). `-hitchms 33`, 3 games.
- **Caveat:** the player's height drifts from 261 up to 278, then back to 265, over the run. So I'm not sure it follows the bore rather than pushing up through rock. **Ask: the tunnel's heading (or its far portal) from #400**, and I'll rerun along it.

| game | avg fps | 1% low | median | worst frame | main thread | GPU | frames over 33 ms per 5 s |
|---|---|---|---|---|---|---|---|
| r1 | 8.5 | 0.2 | 22.3 ms | **5456 ms** | 104.6 ms | 12.9 ms | 27, 15, 12 |
| r2 | 7.3 | 0.3 | 14.0 ms | 3936 ms | 95.1 ms | 12.6 ms | 8, 7, 22, 3 |
| r3 | 4.6 | 0.5 | 17.1 ms | 2105 ms | 186.3 ms | 31.5 ms | 7, 11, 11 |

- **Pass (no frame over 33 ms on entry): FAIL.** The first spike (808 ms) comes on the first moving frame, 3-4 m from the start. Spikes of 0.6-5.5 s then keep coming all the way along (r1: 808, 601, 5456, 880, 1359, 2220, 1297, 1633 ms). The GPU is fine (13 ms); this is the main thread (95-186 ms average).
- The runner reads 131 cave chunks around the run (56 meshed, 6 buried, 21k tris), so cave/tunnel geometry is in play. No log line explains the spikes. The 21 stone colossi build at load (frames 78-122, 2-360 ms each) and are done long before the run; WideShadow redraws cost under 10 ms CPU.
- **Cause and owning system: not yet.** Round 3 crashed after its measurement was logged (native "UNKNOWN", no managed stack; at exit, it seems). The job stops on any crash, so the Profiler run never happened. It's re-queued alone as q137b.job at the end of the current chain. If you want it sooner, say so and I'll move it up.

Cost: laptop total $941 (laptop session e163d8ab; 1 build, 4 games).

## Job 95: A-124 row 1 one build per person (merge #387 db79d9f8 = B vs its first parent 509022e4 = A), 2026-11-16 (q136.job): load PASS; frame level except B's first game (+0.30 over all rounds, at the bar)
**Setup:** local builds, 1920x1080, Medium, uncapped, 12:00, Clear, arms alternated, 3 rounds. Each game launches straight into town 73's centre (`-goto 2972,-885`, `-benchspot 2972,-885,0`), a fresh load every time, and holds 60 s. Then one Profiler game per arm (BProfileTools, Creature/FaunaDirector kept).

**Load (`[fauna build]` lines, per game):**

| | blobs ms (r1 / r2 / r3) | build frame ms (r1 / r2 / r3) |
|---|---|---|
| A | 73 / 139 / 132 | 607 / 936 / 721 |
| B | 76 / 81 / 123 | 521 / 638 / 756 |

- **Load +50 ms or less: PASS.** B's blob bakes and build frame are no slower than A's. The spread between games (up to 300 ms on the build frame) is bigger than any arm difference.
- Memory: gfx 668 MB in both arms. System memory: B 2528-2731 MB, A 2571-2776 MB. There's no "blob memory" line in the log, so the process figures are the nearest I have; no change shows.

**Frame (town held in view):**

| | GPU by round | mean GPU | median frame | CPU |
|---|---|---|---|---|
| A | 16.0, 15.7, 15.5 | 15.73 | 18.07 | 19.83 |
| B | **17.0**, 15.5, 15.6 | 16.03 (+0.30) | 18.4 | 20.0 |

- Rounds 2-3 alone: B 15.55, A 15.60, so level. Round 1 is each arm's first launch of a freshly built player. Both read high (A +0.4, B +1.4 over their later rounds), B more so; I'd put that down to first-launch warm-up, not the change. The profiled game reads B 16.0 vs A 16.1.
- **Frame +0.2 ms or less:** PASS on rounds 2-3 and the profiled game. The all-rounds mean is +0.30 because of B's first game. If you want it settled, I can rerun with a throwaway warm-up launch per build first.
- Profiler (Medium, median ms per frame, B vs A): CreatureRenderSystem on main 0.314 vs 0.312; PoseJob on workers 1.31 vs 1.23 (+0.08); FaunaDirector.Update 0.262 vs 0.257. Draw calls aren't in the runner or the capture analysis here; RenderDoc can count them if you want that row.

Cost: laptop total $940 (laptop session e163d8ab; 2 builds, 8 games).

## Profiler: 11-16 queue plan, and three poses I need
**Chained on the laptop:** 95 (running), 96 (tunnel; heading probed with -benchface), 86 rebuild (q128c), 94 (q135b at the branch tip), 97 (q138), 99a (q139). The 97/98/99 builds chain: 97 B = 98 A = fe23fc6, 98 B = 99a A = 84d7d57, 99a B = 99b A = 6ce454c, so each later job reuses one build.
- **97 (wood grain):** the card's "town gate" isn't located, so I stand 15 m and 80 m south of town 73's centre looking north.
- **99a (far herds):** the "open grassland vantage" isn't located either. I'm using job 81's summit vantage (`-benchspot -2496,294,960,55`), which looks over the town-e herd ground at 300 m-1.5 km, plus town 73 at dusk. Say if you want a different vantage and I'll rerun that view.

**Asks (poses I can't find here; the R-34 pose list is on the main PC):**
1. **Job 98:** boulder-2, wall-2 and cave-2 as `-benchspot x,y,z,yaw` (or `-goto` + yaw). The card gives one point (-3224.5,1602.0) for "boulder-2 and wall-2"; I need each pose's height and yaw.
2. **Job 99b:** a sea spot beside a dolphin pod or trout school (x,z and yaw), or a log line I can grep for a pod's position.
3. **Job 103:** the Tundra Frostdeer herd's position. 103's other view is 99a's, so it will use whatever 99a settles on.

## Job 86: R-28 row 2 cobble parallax (render/cobble-depth ce3ff5a7 = B vs its merge-base main 5b953a34 = A), 2026-11-16 (q128b.job): **INVALID: B's build shipped without the terrain pass** (FXC crashed compiling it); rebuild queued
**What happened:** both builds succeeded here (BC1091 is fixed). B's build log has, twice: `Shader compiler: Compile Punchy/Terrain Surface - ForwardLit, Fragment Program: Lost connection with shader compiler process. Suspected crash in FXC.` (d3d11, "Protocol error - failed to read magic number"). In every B game the ground isn't drawn at all: flat blue where the terrain should be, with houses, grass and props floating on it. A's build log has no such line.
- So the timed table is meaningless. B reads 5-10 ms GPU "cheaper" (Medium desert 7.67 vs 14.2, town 11.27 vs 16.6) only because it draws no terrain. I'm not reporting it as a result.
- The same build log also warns `use of potentially uninitialized variable (MicroFades) at TerrainSurface.shader(215)` (d3d11). Worth a look under rule 24 either way.
- **Is the crash the shader or the laptop?** I can't tell from one build. A fresh B build (q128c.job, to a new folder) is chained after job 96. It stops before the games if FXC crashes again; if not, it runs the original spec. If the main PC's build drew terrain, a crash that repeats here points at FXC on this machine (memory or a timeout on a heavy ForwardLit variant: 32 variants were logged in flight). The render lane may want to check the ForwardLit compile time with the 3-step parallax loop.

Also (profiler lane, from the supervisor's 11-15 note): the `-maxqueued` clamp is on `b/fix-maxqueued-clamp` 2873ed81 (one line in FrameRateCap.cs: parsed values now floor at 1). Not yet compiled here (Unity is busy with the queue); I'll compile it between jobs.

Cost: laptop total $935 (laptop session e163d8ab; 2 builds, 24 games).

## Job 92: A-115 lamplighter glow (fauna/lamplighter a96f48d8 = B1 vs base 4006cab = A) and A-116 notice boards (fauna/notice-board-life 9a1694eb = B2 vs base 3b192717 = A), 2026-11-15 (q133.job, q134.job): frames PASS both; **B1's far-map rescan costs about 4 ms of worker time a frame at dusk**; B2's NoticeSheets.Tick has no Profiler marker
**Setup:** both branches had merged by run time, so each is measured against its own base. B2 from the shelf, B1 and its base built here (runner checked). 1920x1080, uncapped, Clear, arms alternated, 3 rounds, Medium and High, 60 s per game. Then one Profiler-captured game per arm at Medium (2000 frames, BProfileTools.Analyze).
- B2 view: town 73's board (`-benchspot 2972,-885,0`), 12:00.
- B1 view: the same town from 100 m south (`-benchspot 2972,-785,180`), `-benchhour 19.2`, while the lamps light.

| job | view | preset | A | B | **delta** | median frame (A / B) | CPU (A / B) |
|---|---|---|---|---|---|---|---|
| B2 boards | town board | Medium | 14.5 | 14.43 | **-0.07** | 17.47 / 17.47 | 18.2 / 18.13 |
| B2 boards | town board | High | 18.93 | 18.93 | **0.00** | 22.23 / 22.17 | 22.53 / 22.5 |
| B1 lamplighter | town at dusk | Medium | 12.0 | 12.03 | **+0.03** | 13.67 / 13.83 | 14.13 / 14.27 |
| B1 lamplighter | town at dusk | High | 16.13 | 16.1 | **-0.03** | 16.9 / 16.97 | 17.7 / 17.73 |

- **Rule 23, frame within noise: PASS** for both. Slow-frame counts are level. Worst frames are 130-510 ms in both arms of B1 (an A-side hitch at this view, not new).
- **B2, NoticeSheets.Tick: not measured.** No sample with "Notice" in its name appears in either capture (`-keep Notice` prints any match). Whatever it costs is inside an unmarked parent. Ask: a ProfilerMarker on NoticeSheets.Tick, and on the Board brain stage, then I'll rerun the after-step alone.
- **B2, brain at the board (worker ms/frame, B vs A):** Brain.Tick 1.80 vs 1.78, BrainJob 1.88 vs 1.87, main-thread Brain.Tick 0.131 vs 0.127. Level, within 0.1. There is no separate Brain.Board marker either.
- **B1, SurfaceGlow:** `SurfaceGlow:FarScanJob` appears only in B. It averages **4.18 ms per frame of worker time** (summed over worker threads), median 0. The longest single call is 25.4 ms. A shows no far scan in its 2000 frames. On the main thread, SurfaceGlow stays under the analyser's print floor in both arms, and the profiled game's median frame is 14.40 (B) vs 14.20 (A).
  - It passes the frame bar, but if "each new system at most 0.1 ms" counts worker time, the rescan is far over it.
  - The capture can't give a clean rescan count: about 0.3 job slices a frame land across threads. "At most once a second" with this much worker time suggests each rescan is heavy. Throttling it harder, or rescanning only the town whose LitCount changed, would cut it.

Cost: laptop total $935 (laptop session e163d8ab; 2 builds, 28 games).

## Job 90: W-164 row 2 garden beds in the ground pass (world/level-gardens c378a480 = B vs main 3b192717 = A), 2026-11-15 (q132.job, q132r.job): PASS (one Medium round spoiled by my own stray editor; clean rerun confirms)
**Setup:** shelf builds (runner checked), 1920x1080, uncapped, 12:00, Clear, arms alternated, 3 rounds, Medium and High. Views: the hermit garden (`-benchspot 140,22,-548,30`) and the default spawn, 60 s each. Then one `-freshisland` start per arm at High for the bake.

**Load (`[start]` ledger, Player.log):**

| | A | B | B - A |
|---|---|---|---|
| island bake (fresh island, High) | 22170 ms | 22138 ms | -32 ms |
| world ready (fresh) | 76.1 s | 74.6 s | -1.5 s |
| chunks start, total (High spawn, warm island) | 45721 | 45738 | +0.04 % |
| chunks start, total (Medium spawn) | 25013 | 24273 | -3.0 % |
| worst chunk apply ms / frame (High spawn / Medium spawn / fresh) | 86 / 67 / 82 | 84 / 68 / 79 | level |

- **Bake within +0.2 s: PASS** (B 32 ms quicker, one start each, so noise). **Chunk stage within +3 %: PASS** (+0.04 % at High; Medium reads 3 % quicker).

**Frame (GPU ms, mean of rounds):**

| view | preset | A | B | **delta** | median frame (A / B) | CPU (A / B) |
|---|---|---|---|---|---|---|
| hermit garden | Medium | 13.27 | 13.35 (r2-r3; see below) | **+0.08** | 14.8 / 14.8 | 15.3 / 15.3 |
| spawn | Medium | 13.17 | 13.2 | +0.03 | 15.77 / 15.77 | 16.03 / 16.1 |
| hermit garden | High | 16.87 | 16.9 | +0.03 | 17.63 / 17.73 | 18.13 / 18.27 |
| spawn | High | 17.13 | 17.37 | +0.23 | 19.63 / 19.67 | 20.0 / 20.0 |

- **Rule 23: PASS.** Medium within +0.1 ms, High within +0.25, CPU level, slow frames level.
- **Spoiled round:** B's first Medium garden game (18:54-18:57) ran while two batch-mode editors I'd started by mistake (a dry run of job 92's spec ran its analysis step) were up; I stopped them by PID within minutes. That game read 14.1 GPU, 20.2 ms CPU, 38 frames over the hitch bar, 1% low 14 fps; every other game read 0-1. report.py's all-rounds row says +0.33 FAIL with it in; I've left it out above. **Rerun 11-15 23:21 (q132r.job, 3 clean rounds each, 0 slow frames in every game): A 13.73, B 13.57 GPU ms (-0.17), median frame 15.57 / 15.27, CPU 16.13 / 15.93. PASS confirmed.**
- The fresh-start row in report.py (+0.40 "FAIL") is a single game during the first stream, there for the ledger only; not a frame measurement.

Cost: laptop total $934 (laptop session e163d8ab; 0 builds (shelf), 26 games).

## Job 91: R-32 row 2 grass blades in every shadow tier (main 244805ae = B, #355, vs main 3b192717 = A), 2026-11-15 (q131.job): PASS
**Setup:** run on its own (job 88 had already run when I saw it folded in as arm C). Shelf builds (runner checked), 1920x1080, uncapped, 16:00, Clear, arms alternated, 3 rounds, Medium and High. Views: the lakeshore meadow (`-benchspot 470,1840`, yaw 0: the card gives no yaw for "facing the trees"; shot in results/sheets/grass_shadows.jpg) and `-place OakGrove`.

| view | preset | A | B | **delta** | main thread (A / B) |
|---|---|---|---|---|---|
| lakeshore meadow | Medium | 13.67 | 13.33 | -0.33 | 11.67 / 11.90 |
| oak grove | Medium | 12.97 | 12.87 | -0.10 | 10.97 / 11.13 |
| lakeshore meadow | High | 16.43 | 16.57 | +0.13 | |
| oak grove | High | 18.13 | 18.3 | +0.17 | |

- **Rule 23 (Medium at most +0.3 ms GPU at its worst view): PASS**; Medium reads a little lower, High +0.13-0.17. CPU within +0.2.
- The grass ForwardLit and the two FloraShadowCache passes on their own aren't separable on the laptop (GPU pass timers read nothing); the whole-frame numbers say the extra WideShadow taps and the stencil pass are small at these views.

Cost: laptop total $932 (laptop session e163d8ab; 0 builds (shelf), 24 games).

## Job 89 (W-168 row 2): needs a shelf build with its island file
- The card asks for one Play in the editor on world/world-pack a74f9c2a (and on main) before building, so each build ships its island file. The laptop builds in batch mode and can't enter Play mode, and a74f9c2 isn't on the shelf.
- **Ask:** shelve Profile-a74f9c2 (after the Play), and the main you want as A, from the main PC. Then I'll run job 89 as specced. Meanwhile I've gone on to job 90.

## Job 88: R-20 row 1 at High (#353: main 3b192717 = B vs 4df85493 = A), 2026-11-15 (q130.job): Medium unchanged; High +0.5 to +1.2 ms GPU, **town 73 over the 1.0 flag**; the medium filter halves it
**Setup:** shelf builds (runner checked), 1920x1080, uncapped, noon, Clear, arms rotated, 3 rounds, Medium and High. Views: town 73 centre (`-benchspot 2972,-885,0`), the forest edge (`-place OakGrove`), the spawn view. Arm "B medium" = B with `-sunshadowfilter medium`, run at every view.

| view | preset | A | B (#353) | **B - A** | B medium filter | **- A** |
|---|---|---|---|---|---|---|
| town 73 | Medium | 14.8 | 15.17 | +0.37 (B's rounds 15.6, 14.9, 15.0) | 15.13 | +0.33 |
| forest | Medium | 12.83 | 12.9 | +0.07 | 13.0 | +0.17 |
| spawn | Medium | 13.37 | 13.33 | -0.03 | 13.73 | +0.37 |
| town 73 | High | 18.5 | 19.73 | **+1.23** | 19.1 | +0.60 |
| forest | High | 16.87 | 17.65 | +0.78 | 17.4 | +0.53 |
| spawn | High | 16.97 | 17.5 | +0.53 | 17.2 | +0.23 |

(GPU ms, mean of 3 rounds; one stalled High forest round left out.)
- **Medium: unchanged within noise** (forest +0.07, spawn -0.03; the town's +0.37 is one 15.6 round, the other two 14.9-15.0 against A's 14.7-14.9). B doesn't change Medium, as intended.
- **High: flag at town 73, +1.23 ms GPU** (rounds 19.5-20.0 vs 18.2-18.9); forest +0.78, spawn +0.53.
- **Fallback, `-sunshadowfilter medium` at High:** +0.23 to +0.60, about half of B's cost, and under the 1.0 flag everywhere. That's the cheaper option if the town's +1.2 matters.
- **Shadow map memory:** graphics memory at High 714 -> **740 MB (+26 MB)** with the 4096 map (the medium filter doesn't change it); Medium unchanged (659 / 658).
- The main-light shadow pass on its own isn't separable here (the laptop's GPU pass timers read nothing; a RenderDoc pair would split it if wanted).

Cost: laptop total $930 (laptop session e163d8ab; 0 builds (shelf), 54 games).

## Job 86: R-28 row 2 cobble parallax (render/cobble-depth 4cd4edd8): NOT RUN, the branch can't build a player (Burst BC1091)
- **Build error (twice, 11-15):** "Burst error BC1091: External and internal calls are not allowed inside static constructors: UnityEngine.Shader.PropertyToID", reached from `CreatureRenderSystem.CompactJob.Execute` (CreatureRenderSystem.Passes.cs:519) -> `CreatureRenderSystem.Decide` -> `DetailPolicy..cctor()` (DetailPolicy.cs:71).
- **Cause:** 4cd4edd8 adds `static readonly int TerrainParallaxId = Shader.PropertyToID("_PunchyTerrainParallax");` to `DetailPolicy`, which Burst jobs read, so its static constructor now makes a managed call that Burst can't compile. Main's DetailPolicy has no such field (editor and Play mode don't Burst-compile ahead of time, so it only shows in a player build).
- **Fix (render lane):** move the id (and the `Shader.SetGlobalFloat` that uses it) out of `DetailPolicy` into a class Burst never touches (e.g. GraphicsSettings or a small `TerrainParallax` static class), or look it up inline with `Shader.PropertyToID` where it's set. Then I'll run job 86 as specced (q128.job).
- (The first try also hit a stale-script error, "Source file ... IslandV2Preview.cs could not be found", that a rebuild cleared; the BC1091 is the real one.)

## Job 87: where a start's time goes (main 3b192717 with the #348 start ledger, shelf build), 2026-11-15 (q129.job): CreatureRenderSystem is most of it (7-23 s of main thread before world ready), then CaveSocketSystem (~2.7 s, 1.2-1.5 s worst frame); chunk apply is small now
**Setup:** High, 1920x1080, uncapped, noon, Clear. One warm-up launch, then per start 3 cache-hit launches and 1 `-freshisland` launch. Numbers from each Player.log's `[start]` ledger (main-thread ms summed from launch to `[stream] world ready` / worst single frame).

| start | world ready (s): hits / fresh | island ready (s): hits / fresh | CreatureRenderSystem (sum / worst ms) | CaveSocketSystem (sum / worst ms) | chunks apply (sum / worst ms) |
|---|---|---|---|---|---|
| default spawn | 55.4, 56.7, 55.4 / 77.7 | ~8.1 / 29.4 | **18,371-23,460 / 1,260-1,343** | 2,550-2,754 / 1,193-1,278 | 86-110 / 23-46 |
| town | 41.0, 41.0, 38.8 / 58.8 | ~8.1 / 29.5 | **10,012-11,333 / 938-1,016** | 2,818-3,018 / 1,284-1,539 | 78-93 / 21-30 |
| forest | 36.2, 34.8, 36.7 / 57.2 | ~8.1 / 29.9 | **6,990-8,774 / 508-563** | 2,661-3,121 / 1,272-1,512 | 84-97 / 24-34 |

- **The top producer by far is CreatureRenderSystem**: 7-23 s of main-thread time between launch and world ready, with single frames of 0.5-1.3 s. It's largest at the default spawn (the colossus slots near spawn; job 64 saw their slot and LOD builds, 0.1-1.8 s each, in the log; the ledger books them under CreatureRenderSystem). **That's the first thing W-168 row 2 should bake or spread.**
- **CaveSocketSystem**: ~2.7-3.0 s per start with one frame of 1.2-1.5 s, the same at every start (it's island-wide, not near the player).
- **Chunk apply is no longer a problem:** 78-110 ms in total, worst frame 21-46 ms (job 64 saw one 2.4 s batch; the 96-chunk batch frames are gone).
- Other sizeable ones (spawn hit 1): FaunaDirector.Update 943 ms (one 805 ms frame), DungeonSpawnSystem 611 / 200, FaunaSpawnGroup and FaunaPopulationSystem ~400 / 260, FaunaDirector.Residents 233 / 231, RibcageSystem 138 / 138; island cache load 1.1-1.3 s.
- **Timeline:** island ready ~8 s on a hit (29-30 s fresh); world ready 35-57 s on a hit (57-78 s fresh). Island-ready to world-ready is where the producers above run.

Cost: laptop total $920 (laptop session e163d8ab; 0 builds (shelf), 13 games).

## Job 85: W-155 row 2 scarp debris and end outcrops (world/scarps 13fbd5cf = B vs 19012b1f = A), 2026-11-15 (q127.job): PASS on GPU at the canyon toe (-0.27); main thread +0.64 there; my river view was under water
**Setup:** shelf builds (runner checked), Medium, 1920x1080, uncapped, 10:00, Clear, arms alternated, 3 rounds. Views: the canyon toe via `-benchface -1530,1790,10` (standing at -1522,1784, yaw -56, pitch -21, facing the wall), the river cut via `-benchface -878,-1462,15`, and a far view 300 m over (800,164) facing west with both scarps in frame. Shots: results/sheets/scarp_debris.jpg.

| view | A GPU | B GPU | **delta** | A main | B main | **main delta** |
|---|---|---|---|---|---|---|
| canyon toe, 10 m | 10.23 | 9.97 | -0.27 | 11.13 | 11.77 | **+0.64** |
| river cut, 15 m | 12.1 | 12.0 | -0.10 | 12.63 | 12.77 | +0.14 |
| far, 300 m up | 9.4 | 9.57 | +0.17 | 11.23 | 11.57 | +0.34 |

- **Rule 23 (B within 0.3 ms GPU of A): PASS** at every view. At the toe the debris blocks fill the foreground on B (the sheet) and GPU reads lower, not higher.
- **Main thread +0.64 ms at the toe** (+0.34 far): not part of the card's bar, but worth a look; ScarpDebrisSystem has no marker of its own in these runs, so a Profiler pass would be needed to name it.
- **River cut: not a real view.** `-benchface` stood the player 15 m "downhill" of the bank, which is in the river: the shot is under water. Treat its numbers as a non-reading; a bank-top spot facing across would do.
- **Bake and counts (logs):** B "373 debris blocks in 16 groups"; scarps bake 136 ms on B vs 147 ms on A. Draw calls and triangles for ScarpDebrisSystem / ScarpSkinSystem aren't printed at run time; ground detail counts near the scarps aren't either.

Cost: laptop total $918 (laptop session e163d8ab; 0 builds (shelf), 18 games).

## Job 84: A-113 denser, more varied temperate woods (flora/tree-variety ac7880fc = B vs main 1746d62a = A), 2026-11-15 (q126.job): FAIL in the oak grove (+0.7 ms GPU); my other spots aren't good temperate-wood views
**Setup:** Medium, 1920x1080, uncapped, 10:00, Clear, arms alternated, 3 rounds. A from the shelf, B built here. The card names its spots only in the lane's shots (no coordinates), so I chose: inside the oak grove (`-place OakGrove`), the lakeshore meadow (`-benchspot 470,1840`), 30 m over (1740,3390), and 280 m over (2200,-2600) facing R-22's fly300 target. Shots: results/sheets/woods.jpg.

| view | A GPU | B GPU | **delta** | A main | B main |
|---|---|---|---|---|---|
| oak grove, inside | 12.6 | 13.3 | **+0.70 FAIL** | 11.13 | 11.37 |
| lakeshore meadow | 13.43 | 13.27 | -0.17 | 12.13 | 12.17 |
| 30 m up at (1740,3390) | 18.67 | 17.97 | -0.70 | 11.37 | 12.07 |
| far, 280 m up | 9.53 | 10.0 | +0.47 | 10.60 | 10.10 |

- **The oak grove is the real reading: +0.7 ms GPU** (rounds 13.2-13.4 vs 12.5-12.7), with B's denser, more varied trees in frame (the sheet shows the added broadleaf crowns). Main thread +0.24.
- **My other three spots don't test the change well** (the shots show it): the lakeshore meadow has no willow or wood in view; the 30 m spot is over a coastal meadow with scattered trees (B reads -0.7 there, and B's main thread is +0.7); the far view looks over a red-pine plain, not temperate wood (+0.47). I'd not use them for the verdict. **The lane's shot poses (a willow bank, a beech grove, a 30 m rise over mixed wood) as `-benchspot` lines would make a clean rerun.**
- **Name to trim (per the card):** with only the grove reading clean, I can't split it by species. Willow LOD0 (~20k tris) is the card's first suspect, but no willow was in my frames.
- **Impostor bake at load:** layer 1 (60 of 214 models) 6.6 ms on B vs 5.9 ms on A, over 5 frames; slowest model 3.75 vs 3.32 ms. Shadow cache: no line in these logs.

Cost: laptop total $917 (laptop session e163d8ab; 1 build, 24 games).

## Job 83: A-110 row 5 far town folk on low-rate brains (fauna/one-population f1747057 = B vs row 4 3d0c8df2 = A), 2026-11-15 (q125.job): PASS, small saving
**Setup:** shelf builds (runner checked), Medium, 1920x1080, uncapped, 10:00, Clear, arms alternated, 3 rounds. Views: town 73 centre (`-benchspot 2972,-885,0`) and 200 m north facing it (`-benchspot 2972,-685,180`). Then one Profiler-captured centre game per arm.

| view | A GPU | B GPU | A main | B main | **main delta** |
|---|---|---|---|---|---|
| town centre | 13.67 | 13.43 | 12.50 | 12.30 | **-0.20** |
| 200 m north | 12.53 | 12.27 | 11.57 | 11.60 | +0.03 |

- **Rule 23 (B no worse than A on the main thread at both views): PASS.** The saving is small: -0.2 ms main at the centre, nothing from 200 m.
- **Brains (Profiler, centre):** on the workers Brain.Tick 1.69 -> **1.56 ms** and Brain.Advance 0.69 -> 0.64 ms per frame (-8%); on the main thread CreatureBrainSystem 0.06 on both, FaunaDirector.Update 0.73 -> 0.69, FaunaDirector.Residents 0.17 -> 0.20. CreatureMind has no marker of its own; it's inside Brain.Tick.
- **`[members]` line:** not in these logs (neither build printed one), so the legs/full counts aren't here. If it needs a switch to log, say which.
- (Both captures' first ~25 s are loading: CaveSocketSystem up to 1.3-1.6 s a frame, FaunaDirector.Update 0.43 s in one frame on A. Not part of the comparison.)

Cost: laptop total $912 (laptop session e163d8ab; 0 builds (shelf), 14 games, 2 analyses).

## Job 82: R-23 row 2 one surface lighting path (render/one-surface 88719cc9 = B vs main 3eeb72d4 = A), 2026-11-15 (q124.job): PASS
**Setup:** shelf builds (runner checked), 1920x1080, uncapped, noon, Clear, arms alternated, 3 rounds, Medium and High. Views: the desert town (`-benchspot -342,560,0`), the R-25 town (2988.8,-920, yaw 0), the summit far view (-2496,294,960, yaw 55). No row 3 arm C had landed when it started.

| view | Medium A | Medium B | **delta** | High A | High B | delta | main thread Medium (A / B) |
|---|---|---|---|---|---|---|---|
| desert town | 11.4 | 11.33 | -0.07 | 13.17 | 12.93 | -0.23 | 13.50 / 13.53 |
| town | 12.47 | 12.53 | +0.07 | 16.6 | 16.07 | -0.53 (A's rounds 15.9-17.2) | 12.43 / 12.53 |
| summit | 9.03 | 8.9 | -0.13 | 12.73 | 12.63 | -0.10 | 12.37 / 12.33 |

- **Rule 23 (a pure move: B within +0.1 ms GPU at Medium): PASS** at every view (-0.13 to +0.07); main thread within 0.1.
- **Variant counts:** not taken. Shelf builds come without their build logs; a local build log (or the main PC's) would give TerrainSurface/Flora/FloraImpostor variant counts. Say if wanted and I'll build one arm here.

Cost: laptop total $911 (laptop session e163d8ab; 0 builds (shelf), 36 games).

## Job 81: A-108 row 2 herds' far form (fauna/far-life d0524eaa = B, `-herdlog`, vs main 697e565f = A), 2026-11-15 (q123.job): FAIL at the summit vantage (+1.1 ms GPU, +1.2 ms main at Medium); hand-over clean
**Setup:** shelf builds (runner checked), 1920x1080, uncapped, 10:00, Clear, arms alternated, 3 rounds, Medium and High. Views: the summit vantage (`-benchspot -2496,294,960,55`), standing 130 m from the town-e herd (`-benchspot 3570.2,-973.1,99`), and the walk in at 6 m/s from 460 m to 35 m from the herd (`-hitchms 30`). Then one Profiler-captured walk per arm.

| view | preset | A GPU | B GPU | **delta** | A main | B main | **delta** |
|---|---|---|---|---|---|---|---|
| summit vantage | Medium | 8.77 | 9.87 | **+1.10** | 12.03 | 13.23 | **+1.20** |
| herd, 130 m | Medium | 8.73 | 8.7 | -0.03 | 10.13 | 10.53 | +0.40 |
| walk in | Medium | 9.53 | 9.6 | +0.07 | 10.47 | 10.97 | +0.50 |
| summit vantage | High | 12.57 | 13.3 | +0.73 | | | |
| herd, 130 m | High | 12.4 | 12.67 | +0.27 | | | |
| walk in | High | 13.07 | 13.37 | +0.30 | | | |

- **Rule 23 (B within +0.3 GPU and +0.3 main at Medium): FAIL at the vantage** (GPU +1.1, rounds 9.7-10.2 vs 8.7-8.9; main +1.2), where "Herds: drawn 89 members 302" are in view. Main thread is also +0.4-0.5 at the herd and on the walk (just over the bar).
- **Where the main thread goes (Profiler walk, Medium):** CreatureRenderSystem self **0.60 ms/frame on B vs 0.19 on A** (+0.41; GatherHerds/WriteHerds have no markers of their own, so they show inside it). FaunaDirector.Comfort the same on both (0.18-0.19); FaunaDirector.Update 0.03 on B. So the herd drawing is the main-thread cost, not the director.
- **Wake frame:** no frame on B's walks stands out near the hand-over: frames over 30 ms are fewer on B (57 in 6 walks) than A (80), up to 81 ms on both, spread along the whole walk (streaming). Nothing points at an 11-animal wake spike; a marker around the wake would catch it if it's under 30 ms.

Cost: laptop total $906 (laptop session e163d8ab; 0 builds (shelf), 38 games, 2 analyses).

## Job 80: streaming spikes (main 3b192717, shelf build), 2026-11-15 (q122.sh): yes, streaming systems spike in the same frames (terrain chunks with colossus builds most often); cave route not measured
**Setup:** Medium, 1920x1080, uncapped, noon, Clear; per route one Profiler-captured game (BProfileTools `-over 8`) and two plain games. Routes: the W-138 north portal (-1596,1164), a 100 m walk north at 4 m/s on the surface road (the bench can't walk inside a bore); `-benchstops townjump` (800 m out from the biggest town, jumped into its middle: #288's flora boost); and `hereentry` into wet cave c13 (1572,8,-2635).

| route | GPU ms | main thread ms | median frame | 1% low fps |
|---|---|---|---|---|
| tunnel exit, 100 m north | 12.7-13.2 | 22.4-24.2 | 20.1-21.4 | 7.9-9.8 |
| town jump (800 m) | 11.9-12.4 | 18.4-21.3 | 16.3-16.7 | 6.0-6.4 |
| cave entry | — | — | — | — |

- **The 8 ms line doesn't fit the laptop:** main-thread frames here are 16-24 ms at Medium, so every frame is over 8 ms (the route logs cap at 300 per game). Below I use frames over **2x the capture's median** instead.
- **Cave entry: not measured.** "BenchRoute: hereentry: couldn't get there, skipped" in all three games: c13's point isn't one the entry walk can reach from 250 m out. A cave spot that `hereentry` takes (or the world lane's walk-in line) would fix it.

**Spike frames (over 2x median) and the streaming systems in their top three samples (over 2 ms each):**
| route | median | frames over 2x | terrain chunks | colossi (slot/LOD builds) | cave | flora | **frames with 2+ systems** |
|---|---|---|---|---|---|---|---|
| tunnel exit | 21.7 ms | 73 | 12 | 40 | 28 | 8 | **25** |
| town jump | 17.1 ms | 170 | 79 | 56 | 30 | 34 | **47** |

- **For #270's scheduler: yes, they stack.** The most common pairs are **terrain chunks + colossus builds** (town jump: 1.1-1.3 s frames) and **cave + colossi** (tunnel: 1.7-1.9 s frames; the cave sockets and CaveSystem.Update at 1.36-1.39 s). The worst tunnel frame (4.15 s) has cave work and terrain chunks together.
- **Caveat:** each capture starts at launch, so its first frames are loading (Init FMOD 1.4-1.5 s, CaveSystem.OnEnable 0.65-0.7 s, IslandV2System 1.2-1.4 s); those are in the counts. I didn't split the counts by time, so some pairs may be from the load; a rerun with \`-skip\` past world-ready would separate them.

Cost: laptop total $900 (laptop session e163d8ab; 0 builds (shelf), 9 games, 3 analyses).

## Job 79: cloud cost (main 3b192717, shelf build), 2026-11-15 (q121.job): clouds cost 0.0-0.4 ms GPU at Medium, up to ~0.8 at Ultra (2.4 at the Ultra shore, noisy)
**Setup:** noon, 1920x1080, uncapped, arms rotated, 3 rounds, Medium and Ultra. Clouds off = `-skyoff 3` (Sky.hlsl's test bits: no cloud march, no far clouds). Views: the hilltop over the sea (-3460,2425, facing west: peak looking out) and the lake shore (-1624,-488) facing east, inland (the bench has no sea-beach pose; a lake shore stands in for "coast").

| view | preset | Clear | Clear, clouds off | **cloud share** | Overcast | Overcast, clouds off | **cloud share** |
|---|---|---|---|---|---|---|---|
| peak | Medium | 9.03 | 8.93 | 0.10 | 8.63 | 8.6 | 0.03 |
| shore | Medium | 22.8 | 22.4 | 0.40 | 23.0 | 22.6 | 0.40 |
| peak | Ultra | 14.37 | 14.0 | 0.37 | 15.07 | 14.27 | **0.80** |
| shore | Ultra | 37.0 (33.7-39.9) | 34.63 | 2.4 (noisy) | 37.13 | 36.13 | 1.0 |

(GPU ms, mean of 3 rounds.)
- **Medium:** the clouds are 0.0-0.4 ms of a 9-23 ms frame (under 2%). Clear vs Overcast differs by under 0.4.
- **Ultra:** 0.4-0.8 ms at the peak; the shore's +2.4 under Clear comes from one 39.9 ms round (Overcast's share there is 1.0).
- **Not the clouds:** the lake shore is heavy anyway (Medium 22-23 ms GPU; Ultra 35-37 ms GPU with CPU 73-85 ms and 1% lows near 1 fps), which is the water (jobs 29, 43) plus Ultra's start-up stalls (job 78), not the sky.

Cost: laptop total $899 (laptop session e163d8ab; 0 builds (shelf), 48 games).

## Job 78: night town light cost (main 3b192717, shelf build), 2026-11-15 (q120.sh, q120a.sh): glow can't be isolated on main; Resolve has no marker; Ultra's 2 fps lows are SurfaceGlow's world bake landing in the window
**Setup:** the R-25 town (2988.8,-920) at midnight, Clear, `-lightlog`: from the square facing north, and 200 m south of it facing north. Medium and Ultra, 1920x1080, uncapped, 3 measured games each (the first with the Profiler on), then one RenderDoc frame per view. The shelf build (3b19271) carried the profiler runner (runnercheck.py).

| view | preset | GPU ms (3 rounds) | main thread ms | 1% low fps | `[lights]` |
|---|---|---|---|---|---|
| square | Medium | 14.4, 14.0, 14.0 | 17.4, 14.6, 14.1 | 11-19 | requests 84, **glow slots 16/16**, real 0/6, dropped 18, indoor 11 |
| 200 m out | Medium | 13.3, 13.2, 13.0 | 15.4, 12.6, 13.3 | 29-38 | requests 53, glow slots 3/16, dropped 0 |
| square | Ultra | 22.9, 21.6, 23.9 | 31.7, 25.5, 30.9 | ~2 | requests 97, **glow slots 16/16**, real 0/8, dropped 38 |
| 200 m out | Ultra | 23.3, 22.8, 22.8 | 28.5, 23.5, 22.6 | ~2 | requests 54, glow slots 11/16, dropped 0 |

- **Glow pass: not measurable as asked.** Glow.hlsl's loop runs inside each lit shader (no pass of its own in RenderDoc), and main has no switch to turn the slots off (`LightBudget.GlowSlots` is a const 16). Square vs 200 m out (16 vs 3 slots) is ~0.9 ms GPU at Medium, but the views differ in everything else too. **Ask:** a `-glowslots N` switch (render lane) would price it in one A/B.
- **`LightBudget.Resolve`:** no Profiler marker by that name (the analysis kept every "LightBudget" sample and found none), so it's either inlined or under 0.03 ms. If it needs a number, a ProfilerMarker around it would give one.
- **Ultra's ~2 fps 1% lows are not the lights:** each Ultra game has a burst of 0.3-0.54 s frames 1-5 s into the measured part (e.g. 398, 393, 493, 519, 522 ms at 55-59 s, another 539 ms at 66 s). The Profiler puts **SurfaceGlow:WorldBakeJob (Burst) at 2.5-3.4 s on the workers in those frames** (FarScanJob 0.3-0.4 s), with Mono.JIT up to 2.8 s; median frames are 22-26 ms. That's start-up work in the measured window again (job 64), worst at Ultra. **Flag for the render lane: SurfaceGlow's world bake is a multi-second worker job that stalls frames when it lands.**
- **Flags (Glow > 0.5 ms GPU, Resolve > 0.2 ms main):** neither can be checked without the two asks above.

Cost: laptop total $895 (laptop session e163d8ab; 0 builds (shelf), 12 games, 4 RenderDoc frames, 4 analyses).

## Job 77: W-155 scarps, rows 1 (world/scarps feab6870 = B) and 1b (4b38a42c = C) vs main 697e565f (A), 2026-11-14 (q119.job): bake within 250 ms; 1b's canyon chunks take 3.4 s to apply (frames up to 810 ms); my rim pose missed the wall
**Setup:** Profile builds, Medium, 1920x1080, uncapped, noon, Clear, arms rotated, 3 rounds.

**Bake (`-freshisland`, 3 starts each):**
| | `[scarps]` (ms) | island ready (s) |
|---|---|---|
| A main | — | 30.7, 31.6, 30.8 |
| B row 1 | 158, 128, 149 | 32.0, 31.5, 31.1 |
| C row 1b | 168, 173, 204 | 31.5, 31.1, 30.5 |
- Both under the 250 ms flag ("2 scarps; ridge canyon wall: rim 211 m, 106 nodes, drop up to 47.8 m; river cut bank: rim 84 m ..."). Island ready moves by under 0.5 s, inside start-to-start noise.

**Canyon chunks (a 1 km run south into the box at 25 m/s, `-hitchms 40`):**
| | GPU ms | main thread ms | `[stream]` batches applied (3 runs) | frames over 40 ms |
|---|---|---|---|---|
| A main | 13.3 | 17.57 | 3, 135 ms total, max 63 ms | 56 |
| B row 1 | 13.33 | 17.93 | 3, 83 ms total, max 34 ms | 87 |
| C row 1b | 13.6 | 18.67 | **9, 3400 ms total, max 810 ms** | 84 |
- **Flag: row 1b's chunks.** On arrival, C applies 9 chunk batches costing 3.4 s over the 3 runs, the worst 810 ms in one frame (main and row 1: 3 batches, under 70 ms each). Main thread +1.1 ms over the run. Whatever 1b adds to the canyon chunks is built on the main thread in the stream's apply step.
- GPU on the run: +0.03 (B), +0.30 (C, at the flag line).

**Rim view (300 frames):** A 11.37, B 11.47, C 11.47 GPU ms; main thread 12.6 / 12.6 / 12.87. **But my pose (the box's north edge, -1568,1856, facing south) stands on a ridge and the canyon wall isn't in frame** (results/sheets/scarps.jpg: the three arms look the same), so this says nothing about drawing the scarps. The card gave no rim pose: a spot on the canyon's rim facing along the wall from the world lane would fix it.

Cost: laptop total $891 (laptop session e163d8ab; 2 builds, 27 games).

## Job 76: R-25 far lights (render/far-lights 17177829 = B, 768ff9ae = C, vs main 697e565f = A), 2026-11-14 (q118, q118b): PASS (B +0.50 / +0.13 at the town, Medium); item 6 saves nothing (C isn't cheaper than B)
**Setup:** Profile builds, 1920x1080, uncapped, 22:00, Clear, `-weatherseed 4`, `-lightlog`, arms rotated, 3 rounds, Medium and High. A is the card's main 697e565f = the branches' base d95e7ff1 plus #307 (colossus climbing; nothing at these views). Beacon: a 3 m line toward it at 0.2 m/s, 40 m over the ground, from (2044, -1261).

| view | preset | A | B | B `-farlights 0` | C (item 6 dropped) | B - A | C - B |
|---|---|---|---|---|---|---|---|
| town, yaw 0 | Medium | 13.57 | 14.07 | 13.77 | 14.1 | **+0.50** | +0.03 |
| town, yaw 201 | Medium | 12.23 | 12.37 | 12.43 | 12.6 | **+0.13** | +0.23 |
| town, yaw 0 | High | 17.23 | 17.5 | 17.33 | 17.5 | +0.27 | 0.00 |
| town, yaw 201 | High | 16.17 | 16.77 | 17.0 | 17.3 | +0.60 (A's rounds 15.1-16.9) | +0.53 |
| campfire, 12 m | Medium | 11.97 | 12.3 | — | 12.47 | +0.33 | +0.17 |
| campfire, 12 m | High | 14.87 | 15.33 | — | 15.47 | +0.47 | +0.13 |
| beacon, 1 km, 40 m up | Medium | 15.37 | 14.7 | — | 14.2 | -0.67 (A's round 1 16.5) | -0.50 |
| beacon, 1 km, 40 m up | High | 19.03 | 19.3 | — | 19.07 | +0.27 | -0.23 |

(GPU ms, mean of 3 rounds.)
- **Pass (B <= +0.5 ms over A at the town, Medium): PASS**, +0.50 facing north and +0.13 facing 201. The far lights themselves (B vs B `-farlights 0`) are ~0.3 ms of that at yaw 0, ~0 at 201. Main thread within +0.05-0.3 ms.
- **Item 6 (C - B): no saving.** C reads equal or up to +0.2 ms slower at the town and the campfire at Medium; only the beacon reads lower, inside its own noise. **Per the card: drop item 6 alone.**
- **`[lights]` at the town, B:** "requests 147, glow slots 16/16, real 16/16, dropped 65, indoor 11 (detail 1.0)": the 16 glow slots are full and 65 requests are dropped.

Cost: laptop total $887 (laptop session e163d8ab; 3 builds, 84 games).

## For the supervisor: the build shelf needs the profiler's runner (11-14)
- `shelf.sh put` overlays **origin/main's Tools/bench**, but the profiler's runner lives on **b/bench-stress** (26 commits ahead of main's Tools/bench). Main's BenchmarkRoute has no `-benchline` (every walk and flight), `-benchface`/facewalk (jobs 66, 67, 73), `-benchcycle`, and other switches the job specs use. A shelved build would silently skip those stops (the route measures only what it knows), so walks would report nothing or the wrong place.
- **Fix (one line in shelf.sh put):** `git -C $PUNCHY archive origin/b/bench-stress Tools/bench` instead of `origin/main`. Or merge b/bench-stress's Tools/bench into main (it's bench-only, no game code).
- Until then I'll build on the laptop for any job whose views use those switches, and use shelf builds only after checking the overlay has them.
- (I haven't pulled 8cb89aa2 yet: job 76 is running from job.sh, and changing a running bash script breaks it. I'll pull when it finishes.)

## Job 75: W-153 row 2 still water (water/truth a8fe44e5 vs main d95e7ff1), 2026-11-14 (q117.job): bake FAIL (+1.9 s, paddies 1.1-1.35 s); frames faster on the branch
**Setup:** Profile builds, High, 1920x1080, uncapped, noon, Clear, arms alternated, 3 rounds. Fresh starts use `-freshisland` (the island cache is bypassed, so every launch bakes). Swamp: a 60 m walk east at 4 m/s from (-20, 62) and from (-1180, -3008), so chunks build on the move.

**Bake (3 fresh starts each):**
| | island ready (s since start) | `[paddies]` |
|---|---|---|
| main | 31.2, 31.1, 30.8 (mean 31.0) | — |
| still water | 33.2, 33.5, 31.9 (mean 32.9) | 36 pools; 1354, 1115, 1336 ms |

- **Pass line (bake within +0.5 s): FAIL**, +1.9 s. The paddies step alone is **1.1-1.35 s** on the laptop (the editor logged 358 ms for ~160k cells); the rest of the difference is spread over the bake.

**Frame cost (GPU ms; main thread ms):**
| view | main | still water | delta | main thread (main / still water) |
|---|---|---|---|---|
| swamp walk at (-20, 62) | 19.47 | 17.33 | -2.13 | 18.33 / 16.60 |
| swamp walk at (-1180, -3008) | 18.87 | 16.93 | -1.93 | 19.10 / 17.57 |
| fresh start, spawn | 17.6 | 16.17 | -1.43 | — |

- **Frames: within the bar, and ~2 ms faster on the branch** (GPU and main thread both). That's more than "expected no slower" explains; the branch changes the water layout (W-153 may move the fingerprint), so the two arms aren't drawing the same water. I wouldn't bank the saving without a like-for-like view.

Cost: laptop total $877 (laptop session e163d8ab; 2 builds, 18 games).

## Job 74: R-21 one waterfall builder (world/waterfall-sheets 54fcdf64 vs main d95e7ff1), 2026-11-14 (q116.job): FAIL at fall 22 (+1.6 ms GPU Medium, +0.8 High); fall 74's spot sits behind water walls
**Setup:** Profile builds, 1920x1080, uncapped, noon, Clear, arms alternated, 3 rounds, Medium and High. The world lane's `-benchspot` lines; shots checked (results/sheets/falls.jpg).

| view | preset | main | waterfall builder | **delta** | main thread (main / builder) |
|---|---|---|---|---|---|
| 20 m in front of fall 22 | Medium | 15.53 | 17.1 | **+1.57** | 14.90 / 14.90 |
| 20 m in front of fall 22 | High | 18.9 | 19.73 | **+0.83** | 17.13 / 17.77 |
| 20 m below fall 74 | Medium | 30.0 | 30.0 | 0.00 | 15.80 / 15.97 |
| 20 m below fall 74 | High | 33.1 | 35.55 | +2.45 (rounds 30.5-36.6: noisy) | 19.03 / 18.37 |

(GPU ms, mean of 3 rounds; stalled rounds left out.)
- **Rule 23 (Medium +0.3, High +0.5): FAIL at fall 22**, clearly (rounds 16.9-17.3 vs 15.4-15.7), where the new sheet fills the middle of the frame. The card's points of interest fit: the near-fall sheets are 32x48 and `PunchyFallWater` loops up to 32 foot boxes per water pixel within the falls' rectangle + 12 m, and here the pool and the sheet are both on screen. CPU within noise at Medium; +0.6 ms main thread at High.
- **Fall 74's spot doesn't show the fall well:** the player lands low on the water and the frame is full of the big flat water walls (the W-153 issue), on both arms, at 30-33 ms GPU. Its 0.0 (Medium) and +2.45 (High, rounds 30.5-36.6 on main) don't say much about the builder. A spot on the bank facing the fall would.
- **Look:** at fall 22 the builder's sheet reads as one soft wide pour where main shows stacked flat panels.

Cost: laptop total $876 (laptop session e163d8ab; 2 builds, 24 games).

## Job 73: R-19 steep rock cost switches (render/steep-triplanar 1e556c4b, on main b66b4c2a), 2026-11-14 (q115.job): only `-rockhighonly` passes both poses
**Setup:** one Profile build of 1e556c4b plus main b66b4c2a (job 66's main build) in the same session; Medium, 1920x1080, uncapped, noon, Clear, arms rotated, 3 rounds. Job 66's mountain poses via `-benchface` (20 m: -3126,2898; 150 m: -3101,3025; yaw -169, pitch -40).

| arm | mountain 20 m | delta vs main | mountain 150 m | delta vs main | rule 23 |
|---|---|---|---|---|---|
| main | 5.87 | | 8.17 | | |
| default | 7.4 | +1.53 | 8.8 | +0.63 | FAIL |
| **`-rockhighonly`** | 5.93 | **+0.07** | 8.37 | **+0.20** | **PASS** |
| `-rockoctaves 1` | 6.77 | +0.90 | 8.27 | +0.10 | FAIL (20 m) |
| `-rockslabpx 40` | 7.63 | +1.77 | 8.7 | +0.53 | FAIL |
| `-rockslabpx 150` | 7.2 | +1.33 | 8.6 | +0.43 | FAIL |
| `-rockoctaves 1 -rockslabpx 40` | 6.67 | +0.80 | 8.07 | -0.10 | FAIL (20 m) |

(GPU ms at Medium, mean of 3 rounds; rounds within ~0.5.)
- **Pick for the Medium default: `-rockhighonly`** (beds and slabs at High and up; Medium keeps the triplanar rock colour and grain): +0.07 and +0.20 ms, inside the bar on both poses.
- One octave halves the close cost (+0.9 at 20 m) and is enough at 150 m, but not up close. The slab screen-size fades don't help at 20 m (the slabs are big on screen there anyway; 40 px even reads above default, within noise of it).
- Main read 5.87 / 8.17 today vs 5.47 / 6.73 in job 66 (another session; 150 m reads differently, so deltas here are only against today's main).

Cost: laptop total $872 (laptop session e163d8ab; 1 build, 42 games).

## Job 72: A-109 far town figures (fauna/far-towns f54d8941 vs its base, main da573e16), 2026-11-14 (q114.job): PASS
**Setup:** laptop (the main-PC agent hadn't taken it). Profile builds, Medium, 1920x1080, uncapped, Clear, arms alternated, 3 rounds. Views: 200 m north of town 73 facing it (`-benchspot 2972,-685,180`) at noon and at dusk 18:30 (home lights, smoke), and the 200 m walk south to the centre at 4 m/s with `-hitchms 40`.

| view | main | far towns | delta |
|---|---|---|---|
| 200 m, noon | 13.07 | 12.93 | -0.13 |
| 200 m, dusk 18:30 | 12.27 | 12.17 | -0.10 |
| walk in (200 m) | 12.45 | 12.7 | +0.25 |

(GPU ms, mean of 3 rounds; one main walk round had a stall and is left out.)
- **Rule 23: PASS** (GPU at most +0.25; CPU 15.7-16.0 on both arms; main thread 11.96 vs 12.11 ms averaged over every game).
- **No new hitch on the walk** (the far-to-real swap): frames over 40 ms, all 3 rounds: main 14 (4 over 100 ms), far towns 4 (2 over 100 ms). The branch's 1% low on the walk is better (29.1 vs 24.6 fps).

Cost: laptop total $870 (laptop session e163d8ab; 2 builds, 18 games).

## Job 71: R-20 sun shadow filter and the 4096 sun shadow map (render/shadow-still 1a380545, 9b01da13), 2026-11-14 (q113.job): FAIL at Medium: the wide filter +0.33-0.50 ms GPU, with the 4096 map +0.43-0.83
**Setup:** Profile builds, 1920x1080, uncapped, noon, Clear (the bench's weather presets; "Sunny" is a day type), arms alternated, 3 rounds. Arms: **low** = 1a380545 `-sunshadowfilter low` (as main), **filter** = 1a380545 default (wide filter from Medium up), **4096** = 9b01da13 (wide filter + 4096 map). Views: the oak grove (1740,3390, job 64's forest start) and the human village (3066,-913), standing and a 30 m walk east at 2 m/s.

| view | preset | low (as main) | filter | **delta** | filter + 4096 | **delta** |
|---|---|---|---|---|---|---|
| forest | Medium | 12.5 | 12.83 | +0.33 | 12.93 | +0.43 |
| forest walk | Medium | 13.03 | 13.53 | +0.50 | 13.87 | +0.83 |
| town | Medium | 12.93 | 13.33 | +0.40 | 13.6 | +0.67 |
| town walk | Medium | 12.2 | 12.57 | +0.37 | 12.77 | +0.57 |
| forest | High | 16.5 | 16.83 | +0.33 | 16.93 | +0.43 |
| forest walk | High | 16.65 | 17.2 | +0.55 | 17.63 | +0.98 |
| town | High | 16.83 | 17.17 | +0.33 | 17.67 | +0.83 |
| town walk | High | 16.2 | 16.73 | +0.53 | 16.9 | +0.70 |

(GPU ms, mean of 3 rounds; one High forest-walk round of "low" had a stall and is left out.)
- **Rule 23 at Medium (<= +0.3): FAIL** for both: the wide filter alone costs **+0.33-0.50 ms**, and with the 4096 map **+0.43-0.83 ms** (the map adds ~0.1-0.35 on top). At High (bar +1.0 for a High-only feature, but the filter is on from Medium up) both are within +1.0.
- **Low with the 4096 map (Low keeps the scene filter):** forest 9.87 -> 10.07 ms GPU (+0.2); 1% low 30.8 -> 31.2 fps. **Low's 50 fps 1% low floor fails in both arms** at this forest start (median frame 12.8 ms, so slow frames rather than the average; I haven't checked whether they're job 64's start-up hitches); the 4096 map doesn't make it worse.
- **Memory:** the 4096 map adds **+24 MB** of graphics memory at Medium/High (662 -> 686 MB) and +12 MB at Low (611 -> 623).
- **Options if Zach wants the look within the bar:** the wide filter from High only (Medium keeps "low": 0 cost at Medium), or the 4096 map from High only (it needs a second pipeline asset, since PC has one for all presets).

Cost: laptop total $869 (laptop session e163d8ab; 2 builds, 78 games).

## Job 69: W-142 ambient details together (world/ambient-details 45897a75 vs main 2078f16c), 2026-11-13/14 (q112, q112b, q112c): FAIL at the lava cave (+0.6 ms GPU Medium, +0.8 High); everything else within ~0.3
**Setup:** Profile builds, 1920x1080, uncapped, noon, arms alternated, 3 rounds, Medium and High. The marsh is a 30 m walk east at 2 m/s (`-benchline`); the rest stand where `-goto x,y,z` puts the player (shots checked: each lands in its cave or spot; the branch's smoke vent shows at the fissure). The 11-13 run (q112) was stopped at lava4 by a low-memory reap of its shell; q112b/q112c resumed it from there with the same builds.

| view | Medium main | Medium W-142 | **delta** | High main | High W-142 | delta |
|---|---|---|---|---|---|---|
| marsh walk (leaves) | 19.43 | 19.4 | -0.03 | 23.83 | 24.03 | +0.20 |
| root cave | 6.37 | 6.7 | **+0.33** | 8.47 | 8.1 | -0.37 |
| fissure (smoke vent) | 9.67 | 9.93 | +0.27 | 13.2 | 13.0 | -0.20 |
| lava cave 4 (seeps; busiest) | 4.37 | 5.0 | **+0.63** | 4.97 | 5.77 | **+0.80** |
| cave 14 | 9.0 | 8.93 | -0.07 | 12.57 | 12.83 | +0.27 |
| cobwebs, cave 2 | 8.93 | 9.23 | +0.30 | 13.43 | 13.53 | +0.10 |
| cobwebs, cave 10 room | 7.73 | 7.77 | +0.03 | 9.23 | 9.27 | +0.03 |
| cobwebs, tunnel 24 | 6.9 | 6.9 | 0.00 | 8.67 | 8.83 | +0.17 |
| cobwebs, tunnel 28 | 8.87 | 8.87 | 0.00 | 12.07 | 12.13 | +0.07 |

(GPU ms, mean of 3 rounds.)
- **Rule 23 (Medium <= +0.3 for all of W-142): FAIL at lava cave 4** (+0.63; rounds 4.8-5.4 vs 4.2-4.5), so the **lava seeps** are the one effect over the bar; at High +0.80. The root cave's +0.33 is at the bar (High reads the other way, -0.37), and the fissure's vent and the cave 2 cobwebs sit at +0.27-0.30. Leaves and the other cobwebs cost nothing measurable.
- **Each effect's share:** one effect dominates each spot, so the table is the split: seeps ~0.6-0.8, vent ~0.3 at Medium, leaves ~0, cobwebs 0-0.3.
- **CPU:** within noise at Medium. At High, the cobweb tunnels show branch CPU up to +2.5 ms and 1% lows down (tunnel 24: 35 -> 9 fps), but that's **start-up work landing in the measured window**, not cobwebs: 0.5-0.6 s frames right after "[stream] batch of 96 chunks applied in 1371 ms" and a 679 ms colossus LOD build (job 64's two causes). Main has them too in the other cobweb caves (cave 2: 6 such frames on main, 9 on the branch; tunnel 28: 7 and 8). Job 64's warm-up recommendation would remove this noise.

Cost: laptop total $866 (laptop session e163d8ab; 2 builds, 19 + 36 + 54 games).

## Job 68: W-141 cave wall trickles (world/cave-trickles 612dbeff vs its base 659b60af), 2026-11-13 (q110.job, q110b.job): c13 +0.73 ms GPU at High (FAIL); c22 not measured (the player doesn't land in the cave); bake +1.6 s on a cache miss
**Setup:** Profile builds, High, 1920x1080, uncapped, noon, arms alternated, 3 rounds.

| view | main | trickles | delta |
|---|---|---|---|
| c13, by the fan room facing west (`-benchspot 1572,8,-2635,-90`) | 8.1 (8.0-8.2) | 8.83 (8.7-8.9) | **+0.73 FAIL** |
| c22 (`-goto 1630,104,1036`) | — | — | **not measured** |

- **c13:** the fan is in view (results/sheets/trickles.jpg); +0.73 ms GPU, CPU +0.3 ms. Rounds don't overlap, so it's real. W-141's trickles are thin translucent sheets in front of a lit wall; overdraw and their shading are the likely cost. A RenderDoc pair would name the draw if wanted.
- **c22: both tries landed the player outside the cave.** `-benchspot 1630,104,1036,0` (floor under the point) and plain `-goto 1630,104,1036` both show the island's surface from below, in both arms, so the 8.7-8.8 ms readings are of that, not of the trickles. **The world lane: please give a c22 spot that `-goto` lands in (or the cave's floor height there).**
- **Bake:** on a cache miss, the cave bake gains "trickles 1631 ms" (main has no such step). On a cache hit the caves come from the cache, with no bake. So +1.6 s only on a fresh island; worth a look if fresh starts matter.
- **NaN:** not checked here (job 66's R-19 check is below).

### Job 66's NaN check (rule 24), 11-13 (q108n.job)
R-19 b30c967f at job 66's four poses, High, `-stopnan 0 -sparkleprobe r19`: **"other bad 0 hot 0", creature marked 0 in all 1,444 probe lines.** Clean.

Cost: laptop total $854 (laptop session e163d8ab; 2 builds, 12 + 6 + 4 games).

## Job 67: W-150 cliff kit (world/cliff-kit 0941bfcc vs its base, main 7552dcf3), 2026-11-13 (q109.job): draws and ground query small (+0.1-0.5 ms GPU, main thread +0.1-0.3); **the bake takes 13.8 s on a cache miss**
**Setup:** Profile builds, 1920x1080, uncapped, noon, Clear, arms alternated, 3 rounds, Medium and High. Views from `-benchface x,z,20,30` (b/bench-stress b68dd844): standing 20 m downhill of the face, facing it (stop face), and a 30 m sideways walk along the face at 2 m/s still facing it (stop facewalk). Canyon pose 2258,-452 yaw 23; mesa pose 2147,1484 yaw -113.

| view | Medium main | Medium kit | **delta** | High main | High kit | delta | main thread (main / kit, Medium) |
|---|---|---|---|---|---|---|---|
| canyon, standing | 6.67 | 7.17 | **+0.50** | 8.77 | 9.1 | +0.33 | 10.57 / 10.83 |
| canyon, 30 m walk | 6.7 | 7.07 | **+0.37** | 8.73 | 8.87 | +0.13 | 10.47 / 10.57 |
| mesa, standing | 8.37 | 8.47 | +0.10 | 10.63 | 9.77 | -0.87 | 11.93 / 11.93 |
| mesa, 30 m walk | 8.3 | 8.23 | -0.07 | 9.77 | 9.9 | +0.13 | 11.73 / 11.67 |

(GPU ms, mean of 3 rounds. High mesa standing: main's rounds 10.3-11.2, so its -0.87 is mostly one slow main round.)
- **Draws:** +0.4-0.5 ms GPU at Medium at the canyon (just over the 0.3 bar), ~0 at the mesa. The canyon pose has more pieces in view.
- **Ground query:** main thread within +0.1-0.3 ms of main on every view, walking or standing. No hitch over 2x median on the walks. A Profiler capture would split out FloorUnder/Deck; at this size I didn't spend one.
- **Draw calls and pieces drawn:** the branch doesn't log them at runtime, so they're not counted here. W-150's own counts (canyon 20 m 54k tris in 65 draws) stand.
- **The bake (the big one):** on a `-freshisland` start, "[cliffkit] 2227 pieces ... from 7057 steep blocks ... **13839 ms** (35781 blocks looked at; heights 8826, faces 3992, accept 775, ...)". Island ready: **41.9 s vs 27.8 s on main** (one fresh start each). The card expected ~47 ms (the ledge part, 239 ms here); the steep-block scan's height sampling (8.8 s) and face fitting (4.0 s) are the cost. On a cache hit the kit loads from the cache (CliffKit blob 414 KB) and costs nothing. Every cache miss (a new seed, a new build that changes the island) pays it, on the main thread before the world is ready. **Worth a card for the world lane:** run the scan as a Burst job or in parallel, or sample heights on a coarser grid first and refine only near steep cells.

Cost: laptop total $850 (laptop session e163d8ab; 2 builds, 50 games).

## Job 66: R-19 steep rock baseline (render/steep-triplanar b30c967f vs its base, main b66b4c2a), 2026-11-13 (q108.job): canyon within the bar, mountain FAIL (+2.4 ms GPU at Medium, 20 m)
**Setup:** Profile builds, 1920x1080, uncapped, noon, Clear, `-weatherseed 4`, `-body default`, arms alternated, 3 rounds each, Medium and High. Views from the runner's new `-benchface x,z,dist` (b/bench-stress 65c3b0ce): the player stands dist m downhill of the face point, facing it, camera pitched up at it (the logged poses below repeat exactly). The first attempt stopped on a crash on main (reported below); this is the full rerun, with no crash in 48 games.

| view (pose) | Medium main | Medium R-19 | **delta** | High main | High R-19 | delta |
|---|---|---|---|---|---|---|
| canyon 20 m (2258,-452, yaw 23, pitch -40) | 7.67 | 7.53 | -0.13 | 9.5 | 9.53 | +0.03 |
| canyon 150 m (2209,-573, yaw 23, pitch -22) | 11.53 | 11.97 | **+0.43** | 14.57 | 15.4 | **+0.83** |
| mountain 20 m (-3126,2898, yaw -169, pitch -40) | 5.47 | 7.9 | **+2.43** | 6.73 | 8.4 | **+1.67** |
| mountain 150 m (-3101,3025, yaw -169, pitch -40) | 6.73 | 7.93 | **+1.20** | 8.7 | 8.17 | -0.53 |

(GPU ms, mean of 3 rounds; rounds agree within 0.3-0.5 ms. CPU moves with the GPU, under 1 ms.)
- **Pass line (<= +0.3 ms GPU at Medium on every view): FAIL** on canyon 150 m (+0.43) and both mountain views (+1.2, +2.4).
- **Baseline answer to Zach's "feasible?":** where steep rock fills the screen, R-19 1c costs about **+2.4 ms GPU at Medium** on the laptop (5.5 -> 7.9 ms, +44%). Where it's a part of the frame (the canyon), it's ~0-0.4 ms. So it's affordable as a look, but not at Medium as it stands.
- **Which part costs:** not measured by pass (the laptop's GPU pass timers read nothing, and a RenderDoc capture only puts it all in the terrain draw). By elimination: the cost is largest where the 1c slab noise is strongest. The mountain faces carry the slabs at full strength; on the canyon and mesa strata faces, R-19 damps beds and slabs to 40% (row 1b), and the canyon 20 m view costs nothing. That points at **1c's value-noise slabs (about 5 noise samples per close rock pixel) and the 1b beds**, not the triplanar base. (Mountain 150 m at High reads 0.5 ms cheaper than main; I haven't explained that one.)
- **Cheap options for the render lane:** slabs and beds at High and up only (Medium keeps the triplanar rock colour), or one noise octave instead of two, or fade the slabs out sooner with screen size. A per-option A/B on the mountain 20 m pose is 20 minutes for me once a branch has switches.
- **Look:** `results/sheets/r19_medium.jpg` (main | R-19, the four Medium views): the canyon wall loses its vertical smears; the mountain's bright speckle field turns to soft slabs.
- **Not done yet:** the NaN check (`-stopnan 0 -sparkleprobe r19` at the four poses). Next time the laptop is between jobs (after job 67), with a line here.

Cost: laptop total $848 (laptop session e163d8ab; 2 builds, 48 + 3 games).

## Job 49e rerun: R-12 warp bake (b/r12-warp-bake 9887361f), 2026-11-13 (q105b.job): saves 0.6-1.2 ms GPU in storms, but the look is wrong: the rims become vertical streaks. Recommend option 1
**Setup:** as q105 (job 49's storm views, High, 3 rounds, 1920x1080, uncapped), with the sampler fix; HazeLut compiles and nothing draws magenta. Arms: bake (default), per-read (`-warpbake 0`, R-12 as merged), main db9ca83e.

| view | per-read | bake | main | bake vs per-read |
|---|---|---|---|---|
| storm noon, 4 km | 19.07 | 18.47 | 19.07 | **-0.60** |
| storm near, 2 km | 19.9 | 18.73 | 19.7 | **-1.17** |
| storm night | 20.0 | 19.3 | 19.67 | **-0.70** |
| under the storm's shadow | 15.27 | 15.37 | 15.37 | +0.10 |

- Per-read and main agree (main has R-12's per-read warp), so the bake would win back most of R-12's +0.55-1.35 ms.
- **The look (results/sheets/r12_bake_rims.jpg, crops of the storm noon and near clouds; full frames in r12_bake.jpg):** the baked maps lose the warp's lean with height, as expected, but worse: every column of the cloud is re-read from one point, so the rims come out as **vertical streaks and curtains** (storm noon especially), and the billowed rim is gone. Per-read and main look the same and keep the billows.
- **Recommendation (Zach's rule, "if the look isn't good, then we'll go with 1"):** option 1, keep R-12's per-read warp and take the cloud shadow map (job 49c). The bake stays on b/r12-warp-bake as a prototype; I don't see a cheap fix for the streaks, since a single warp per column is what saves the time. Zach to confirm from the sheet.

Cost: laptop total $845 (laptop session e163d8ab; 1 build, 36 games).

## Crash on main b66b4c2a during job 66 (11-13): a 129 TB "Shader" allocation a few seconds after load
- **Where:** Profile build of main b66b4c2a (with the bench overlay), Medium, 1920x1080, `-goto 2266,-434 -benchface 2266,-434,20`, noon, Clear, `-weatherseed 4`, `-body default`. Game 4 of job 66 (round 2 of main); rounds 1 of both arms and round 2 of the branch at the same view were fine.
- **What:** "Could not allocate memory: System out of memory! Trying to allocate: 129219889222144B with 16 alignment. MemoryLabel: Shader" (Allocators.h:156), on the main thread, about 1-3 s after "BenchRoute: world ready at 8.9 s". The last game lines before it: "WaterSwells: shore field built (160x160, 57 m cells)" and a CreatureSnapshotSystem buffer grow. Native stack only (UnityPlayer, no managed frames); memory in use was normal (default 508 MB).
- **Reading:** a garbage size reaching a shader-labelled native allocation (a GraphicsBuffer or a material/shader property array created from an uninitialised count is the usual way). First time I've seen it in the bench logs. Log kept as results/q-q108-medium-canyon20-main-cs100-2.log on the laptop.
- **Job 66:** stopped at the crash (the runner's rule); it reruns in full after the 49e rerun (q105b, building now). If it recurs, I'll report the rate.

## Job 49e: R-12 warp bake, 2026-11-12 (q105.job): INVALID, the bake build drew magenta; fixed (b/r12-warp-bake 9887361f), rerun queued as q105b
- **What went wrong:** 26e26ec1's HazeLut pass 3 didn't compile ("Unrecognized sampler 'sampler_srcweathermap'"). That pass samples `_SrcCloudMap` with the weather map's sampler, and the weather map isn't read in that pass, so the compiler strips both. In the game, HazeLut is "not supported on this GPU", and the terrain and water draw magenta in **both** of that build's arms (bake and `-warpbake 0`). The sheet shows it (`results/sheets/r12_bake.jpg`).
- **So the numbers below aren't the bake's cost:** bake -1.6 to -2.7 ms and perread equal to main come from broken frames. Main db9ca83e is fine (stormnoon 19.55, stormnear ~20-23 with one stalled round, stormnight 19.83, shadow 15.0).
- **Fix:** 9887361f on b/r12-warp-bake (profiler prototype) uses `sampler_SrcCloudMap` for both passes; it's read in both. **q105b** reruns the same views and arms after job 66, with shots for Zach.

## Job 45k: far wave field, old rings retired (b/water-rows-fixes 9357db50), 2026-11-12 (q106.job): Medium FAIL on the swim (+1.3 ms GPU; the far field alone +0.8); shore and cave pass; High shore lost to stalls
**Setup:** Profile build of 9357db50; arms far (default: cuts 4 fine field plus the far field), nofar (`-waterfar 0`: fine field only, rings off), off (`-waterfield 0`: the old rings); High and Medium, 3 rounds, 1920x1080, uncapped. Bar: far field <= +0.3 ms GPU over off at Medium.

| view | preset | off | nofar (fine only) | far (default) | far vs off |
|---|---|---|---|---|---|
| lake swim (40 m line) | Medium | 17.57 | 18.1 (+0.53) | 18.87 | **+1.30 FAIL** |
| lake swim | High | 19.65 | 19.6 (-0.05) | 21.03 | **+1.38** |
| lake shore | Medium | 20.0 | 19.93 | 19.9 | -0.10 PASS |
| lake shore | High | (stalled) | (stalled) | (stalled) | — |
| cave pool | Medium | 13.9 | 14.0 | 13.9 | 0.00 PASS |
| cave pool | High | 16.4 | 16.7 | 16.1 | -0.30 |

- **The far field costs ~0.8 ms (Medium) to ~1.4 ms (High) GPU while a trail is in view** (far vs nofar on the swim); with no swimmer near (shore, cave) it costs nothing. At Medium, the fine field alone is +0.53 on the swim this time (job 45i read ~0; the swim view and build differ).
- **Feel:** the swim's 1% low is far better with the fields (Medium 31 fps far, 29 nofar, 6 off; High 11 / 16 / 3.5): the old rings arm stutters.
- **Stalls (not the water):** from 20:34 to 22:25 every view had games with single 56-61 s frames, in all three arms, and the High shore games ran at 0.4-7 fps (main thread 280-450 ms) in all arms, including `-waterfield 0`. Medium at the same spot was normal (20 ms). Yesterday afternoon three Unity.exe processes were open on the laptop besides the bench; I can't tell what ran during these games. **The High shore row needs a rerun on a quiet laptop.**
- **Shots for Zach:** `results/sheets/far_field_high.jpg` and `far_field_medium.jpg` (rows swim, shore, cave; columns far, fine only, old rings). On the swim the fine and far arms look the same at the shot's moment (the trail is still inside the 32 m square at the line's end), and the old rings arm shows the rings. A trail beyond 32 m needs a longer line.
- **Suggested next step (for the supervisor/Zach):** the far field misses the Medium bar by ~0.5 ms. Options: run it at a lower rate or resolution (15 Hz, 0.5 m texels now), only at High, or only while the trail actually extends past the fine square.

Cost: laptop total $842 (laptop sessions 0a48ccdb, e163d8ab; 49e: 2 builds, 36 games; 45k: 1 build, 54 games).

## Job 64: where start-up time and start-up hitches go (main b66b4c2a), 2026-11-12 (q104.sh, startup.py): benches at the default spawn measure while the world is still streaming; two main-thread builds make the 1-3 s frames; culling isn't the start's cost
**Setup:** one Profile build of main b66b4c2a; 1920x1080, High, uncapped, noon, Clear, `-body default`. Per start: one warm-up launch (discarded), 3 cache-hit launches, 1 `-freshisland` launch. Each game is the bench's `here` stop (10 s settle, 60 s measured). The first hit and the fresh launch of each start also had the Profiler on from process start.

**Time line (seconds from process start; cache hits are the mean of 3):**

| start | island ready | player in | `[stream] world ready` | measured 1% low (fps) | fresh: island / player / world ready |
|---|---|---|---|---|---|
| default spawn | 9.4 | 11.0 | **63.6** (60.9-67.3) | **3.0, 8.6, 8.3** (fresh 2.4) | 33.5 / 34.7 / 86.8 |
| town (`-place HumanVillage`) | 9.5 | 10.9 | 45.3 | 22.3, 23.7, 21.3 | 33.2 / 34.4 / 69.8 |
| forest (`-place OakGrove`) | 8.0 | 9.3 | 35.8 (32-42) | 22.3, 28.0, 29.4 | 27.4 / 28.3 / 51.6 |

- **Island ready on a hit is ~8-9.5 s here, not ~4.8 s.** The cache read itself takes 1.4 s ("cache hit ... 24.43 MB 1367 ms"); the rest comes before it. A miss adds ~24 s.
- **The player is in at ~10 s, but streaming runs on to 35-67 s.** At the default spawn the bench's measured window starts before `world ready`, so the spawn numbers include the end of loading. Town and forest mostly finish before measuring starts.

**The 1-3 s frames (all at the default spawn, inside the measured window, none at town or forest):**
1. **A terrain stream batch applied in one frame:** "[stream] batch of 96 chunks applied in 2448 ms", then the 3413 ms frame (spawn hit 1, at 65.6 s, 2 s before `world ready`; load boost 6x).
2. **Colossus LOD builds on the main thread:** "[colossi] lod MagmaSerpent ... built in 1291 ms" then a 1291 ms frame (hit 3); hit 1 logged LOD builds of 0.8-1.8 s (WalkingOak 1394, CharredTreant 1621, SkyWhale 1799). The colossus slot builds and "made solid" steps also cost 30-200 ms each, one slot per frame over ~20 frames.
- Spawn fresh had four 1.2-2.6 s frames at 78-85 s, just before its `world ready` at 87 s, with no build line next to them (most likely the same two causes).

**Hitch causes in the Profiler captures (frames over 2x the settled median; the quit frame is left out):**

| cause | frames | ms (sum) | where |
|---|---|---|---|
| ParticleSystem.EndUpdateAll | 8 + 4 | 421 + 208 | spawn |
| Render loop (cull/draw) | 2-7 per start | 91-356 | everywhere |
| TerrainStreamingSystem | 1-5 per start | 50-269 | spawn, town |
| FloraSystem.LateUpdate | 1-4 per start | 42-190 | everywhere |
| FaunaSpawnGroup / ColossusWalker | 2 / 3 | 95 / 153 | spawn |

- **Caveat:** each capture holds 2,000 frames (about 48 s) at its 1 GB memory cap and starts at frame ~278, so the first seconds after the first frame aren't in it. Splash and first-frame times weren't taken from these logs.
- **Tiered culling (#270):** the cull and draw work in hitch frames is 2-7 frames of ~50 ms per start, against 1-3 s for the builds above. **Region or cluster culling wouldn't shorten the start or remove its big hitches; the cost is in building and applying content on the main thread.** Visible draws and instances per frame and the CPU culling ms weren't logged in this run.

**Recommended bench warm-up:** start measuring at `[stream] world ready` + 5 s rather than a fixed time after the player is in. With a warm cache that's about 70 s at the default spawn, 50 s at the town and 40 s at the forest; double those for a fresh island. Until the runner does that, avoid the default spawn for measured stops (town and forest starts measured clean).

**Small fixes to card:**
- Cap the chunks applied per frame while the load boost is on (one batch took 2.4 s in one frame).
- Build colossus LODs off the main thread, or one part per frame (0.8-1.8 s each now).
- Runner: `here` waits for `[stream] world ready` before its settle (profiler-side; I can do it on b/bench-stress if the supervisor agrees).

**Note:** for most of this job, about 12 duplicate `freezesample.sh` samplers (left over since 11-11) were running, each polling the game every 5 s. They're stopped now (one left). Absolute ms may be a little high; the spawn-vs-town-vs-forest differences stand.
Cost: laptop total $839 (laptop sessions 0a48ccdb, e163d8ab; 1 build, 15 games).

## Job 56: W-132 far-lite (world/far-lite 4eabc7c7 vs main cc835cf6), 2026-11-12 (q102.job, q103.job): flight -6 ms GPU, ground within noise or better, hilltop +0.3/+0.5 (FAIL, small); skirt PASS, far disc saves 2.2-2.4 ms
**Setup:** Profile builds, 1920x1080, uncapped, `-body default`, `-weatherseed 4`, arms alternated, 3 rounds each.
- Views: (a) ground, `-place meadow`, noon; (b) hilltop `-3460,2425` facing west, 18:00, Clear; (c) a 1.5 km line west from `-3000,2425` at 300 m and 25 m/s (land, then sea), noon.
- Extra leg (q103) on the branch only, High: horizon skirt off (`PUNCHY_FARSKIRT=0`), far disc off (`PUNCHY_FARDISC=0`), stronger sun road (`PUNCHY_SUNROAD=2`), against default, at the flight at 18:00 and noon and at the hilltop sunset.

**Main comparison (GPU ms, mean of rounds; main/render thread ms from the route line):**

| view | preset | main GPU | branch GPU | delta | main thr (main/branch) | render thr (main/branch) | 1% low fps (main/branch) |
|---|---|---|---|---|---|---|---|
| (a) ground | High | 17.4 | 17.27 | -0.13 | 22.5 / 23.1 | 11.0 / 10.4 | 7.8 / 9.2 |
| (a) ground | Ultra | 22.43 | 20.67 | **-1.77** | 37.4 / 35.6 | 17.1 / 15.1 | 9.9 / 14.0 |
| (b) hilltop | High | 10.67 | 11.0 | **+0.33** | 14.3 / 15.4 | 4.1 / 4.2 | 31.1 / 25.8 |
| (b) hilltop | Ultra | 13.13 | 13.67 | **+0.53** | 20.5 / 21.9 | 5.3 / 5.2 | 18.4 / 21.9 |
| (c) flight | High | 24.4 | 18.2 | **-6.20** | 22.4 / 20.4 | 5.8 / 5.2 | 15.4 / 10.9 |
| (c) flight | Ultra | 25.27 | 19.13 | **-6.13** | 28.2 / 27.6 | 7.9 / 6.9 | 11.6 / 11.8 |

- (High flight: round 1 of both arms had a 20 s frame, the first game after the builds, and is left out.)
- **Pass lines:** (c) PASS by a wide margin (frames over the sea: slow-frame count 941 -> 331 at High). (a) PASS (High noise, Ultra faster). **(b) FAIL, small:** the branch is slower at the hilltop in every round (High 10.4-11.1 vs 10.8-11.3; Ultra 13.1-13.2 vs 13.6-13.8). The view looks over the sea at sunset, so the sun road (analytic, on the far water) is the first suspect; the q103 road2 arm adds a further +0.23 there.
- **Hitches over 2x median:** no branch-only pattern. ~0.5 s frames show on both arms (main: all 3 High ground rounds; branch: 2 High ground rounds, 1 High hilltop, 1 High flight); that's the laptop's 0.5 s present stall seen before (q50), not the far shaders. Ultra worst frames are lower on the branch (hilltop 55 vs 79 ms, ground 86 vs 226).
- **Not measured: the first 20 s after load at (b).** The route measures after the stop settles, so variant warm-up in the first 20 s isn't in these numbers. A `-benchframes` per-frame dump from load would cover it; say if it's wanted (it fits into job 64's start-up run).
- **NaN dot:** the Ultra hilltop shots of both arms carry the bloom dot at (1060, 224); reported under R-18 above (merged as #283).

**Extra leg (branch 4eabc7c7, High; GPU ms, delta vs default):**

| view | default | skirt off | disc off | sun road 2 |
|---|---|---|---|---|
| flight 18:00 | 18.93 | 18.8 (-0.13) | 21.3 (**+2.37**) | 19.2 (+0.27) |
| flight noon | 18.3 | 18.43 (+0.13) | 20.5 (**+2.20**) | 18.33 (+0.03) |
| hilltop sunset | 10.83 | 11.87 (+1.03, rounds 10.9-12.7: noise) | 10.73 (-0.10) | 11.07 (+0.23) |

- **Skirt: PASS** (costs -0.13 to +0.13 ms GPU on the flight, under the 0.3 bar).
- **Far disc: a win of 2.2-2.4 ms GPU** on the flight (and 0.6-1.0 ms render thread); nothing at the hilltop.
- **Sun road 2:** about +0.25 ms at sunset views, 0 at noon; near noise, but consistent in direction.
- **Draws and the Water/Skybox pass times weren't recorded:** per-pass GPU timers report nothing on this laptop (TESTING.md), and draw counts need a RenderDoc capture. If the supervisor wants the hilltop +0.3 split by pass, a RenderDoc pair of (b) on both builds would name it.

**Shots:** every arm and view, `q102-shots/` and `q103-shots/` in the Punchy-wt bench results.
**Note:** this report was written by a second account picking up the profiler session after the first hit its usage limit; the chain (job 64 next) carried on unattended.
Cost: laptop total $835 (laptop sessions 0a48ccdb, e163d8ab; 2 builds, 72 games).

## R-18: the bloom circle reproduces, at Ultra only, on main too (11-12)
**Zach found it in job 56's shot** `q102-shots/ultra-hilltop-main/spot.png`, Punchy-wt results.
- **What it is:** a bloom halo round one black centre pixel at **(1060, 224)** of the 1920x1080 frame, on a dark pine near its top. That's the NaN pattern: the bad pixel draws black, and bloom spreads it white.
- **Where it shows:**
  - the same pixel in **both Ultra shots**, main cc835cf6 and world/far-lite 4eabc7c7, from separate games;
  - **neither High shot** of the same view.
- **What that tells R-18:**
  - it's on main, not from far-lite;
  - it's **Ultra only**, so look at what Ultra turns on for plants (shadows, far trees, flora detail);
  - it's **repeatable**, so a RenderDoc capture of this view at Ultra should hold it every time.
- **To reproduce:** a Profile build of main, `-gfx Ultra -benchroute -benchstops spot -benchspot -3460,2425,270 -benchhour 18 -benchweather Clear -weatherseed 4 -body default`, 1920x1080; the dot is at (1060, 224) of the spot stop's view.
- **Crops:** lanes/profiler/shots/nan-dot-hilltop-ultra.png (Ultra main, Ultra far-lite, High main, High far-lite).
- **Next:** the profiler can take that RenderDoc capture (pixel history on (1060, 224) names the draw and pass) as soon as the queue allows, unless R-18's owner takes it first. Say which.

## R-18: Zach placed the bloom circle (11-12)
- **The view:** Zach saw it at the **hilltop at sunset**, job 56's view (b): the player at `-3460,2425`, the camera facing west and looking down, 18:00, Clear. The scene was lit blue by the moon.
- **What he saw:** "a pure white dot a few pixels wide near the top of a tree".
- **When:** job 56 ran that view at High from 09:20 to 09:40 and at Ultra from 10:50 to 11:20, alternating world/far-lite 4eabc7c7 and main cc835cf6. Which build showed it isn't known.
- **So it's on a tree top: the flora shader (or impostors) at dusk, under the blue moon's light.** It's not the far water. The stop-end shots of that view (q102-shots/*-hilltop-*/spot.png) are clean, so it comes and goes.
- **To catch it:**
  - the profiler can run that view with `-sparkleprobe hilltop` once R-18 row 1 lands;
  - meanwhile, RenderDoc frames of it, both builds, to read the bad pixel's draw.
- **Job 56's extra leg (q103, next)** runs that same view at High with the sun road at 1 and 2. A shot per stop won't catch a transient, but the RenderDoc pair can follow.

## For job 65 / R-18 row 2: what was on the laptop screen 11-12 (the white bloom circle Zach saw)
**Only job 56 ran on the laptop this morning** (q102.job: world/far-lite 4eabc7c7 against main cc835cf6, 1920x1080, uncapped):

| time | preset | view |
|---|---|---|
| 09:00–09:20 | High | ground, `-place meadow`, noon |
| 09:20–09:40 | High | hilltop `-3460,2425` facing west, 18:00 (the sun low over the sea) |
| 09:40–10:20 | High | the 300 m flight west from `-3000,2425`, noon (over land, then the sea) |
| 10:20–10:50 | Ultra | ground |
| 10:50–11:20 | Ultra | hilltop at 18:00 |
| 11:20 on | Ultra | the flight |

- **The shots don't show it.** Shots are taken only at each stop's end, and those are clean; the only white is the "E sit" prompt.
- **Before that,** from about 02:30 to 08:30, job 51 (village and forest at night, hilltop, flight), job 50 (two players: rapids, lake, town at 23:00, roost, storm) and the job 56 builds ran. Nothing was flagged during those.
- **If Zach remembers roughly when he saw it, the table names the view.** The sun-low-over-the-sea view, and the flight over the sea, are the likeliest places for a NaN in the sun road or far water: rows 4 and 4b of `far-lite` changed both. Both builds ran those views.
- **From now on** the profiler adds `-sparkleprobe <view>` to its games (rule 24d) once R-18 row 1 lands the flag, and reports any NaN count above 0 with its view.

## Zach's direction, 11-12 (in the profiler session): R-12 keeps the cloud warp
After seeing the comparison sheet (job 49's storm views: before R-12, R-12, R-12 with `-skyoff 1024`), Zach said: "R-12 with warp off makes the clouds look like pills again. The regular shots labeled R-12 look good."
- **The warp stays.** None of the trims that drop it are wanted: `-skyoff 1024`, or anything that reads the maps straight.
- **Its cost is +0.55–1.35 ms GPU where a storm is in view** (jobs 49, 49b, 49d). The cheap march trims are exhausted.
- **What's left for the supervisor and the sky owner:**
  1. **Accept it, paired with the cloud shadow map** (job 49c: −0.75 to −1.3 ms over forests, no visible change). The net is about even or better on most views. The profiler recommends this.
  2. **Bake the warp into the weather and cloud maps.** That keeps the ragged rim but drops the lean with height. The look would need Zach to judge new shots before any merge.
  3. **Rule 23's preset route** (warp at High/Ultra only) would bring the pills back at Medium and Low. Given Zach's reaction, the profiler wouldn't suggest it.

## Job 50: two-player crash and desync check on main 6c3588b, 2026-11-12 (q101.sh): PASS on what's automated; talk and gear not checked
**Setup:**
- One Dev build of origin/main 6c3588b, plus the profiler's TwoPlayerRoute overlay (lanes/profiler/scripts/TwoPlayerRoute.cs.txt; build-only, not in the game).
- Two or three instances on the laptop: 1280x720, `-fpscap 30`, `-weatherseed 4`, `-body default`.
- **The host** walks the route once a client is in, 60 s a stop:
  - the rapids below fall 74;
  - the lake (swim);
  - the town at 23:00;
  - the bat roost;
  - the storm spot in Storm.
- **Each client** keeps itself beside the host.
- Every 10 s, each instance logs its position, the other players' positions and looks, the five nearest creatures by ghost id, the hour, the weather, and the exception and error counts. tpcompare.py lines them up stop by stop (q101-compare.txt).

**Run 1** (a script bug launched both clients at once, so three players for the whole route):
- Client 2 left during the lake stop, and client 1 during the storm.
- 0 crashes, 0 exceptions on all three.

**Run 2** (the card's sequence):
- Client 1 did the whole route and left 20 s into the storm.
- Client 2 joined (the rejoin) and left after 2 minutes. The host carried on to the end.
- 0 crashes, 0 exceptions on all three. The rejoin did not hit #259's GameAudio crash.

**Checks (both runs):**

| check | result |
|---|---|
| world check | B4F63E24 on every machine, every join "has the same world; welcome" |
| positions | each side sees the other exactly where it is (gap 0.0 m once settled; 1.6 m once, mid-move) |
| hour | the same within about 0.1 h at matching moments, including the town at 23:00 |
| weather | the storm's rain 1.0 on both sides; Clear elsewhere |
| creatures (within 120 m) | similar counts (for example 66 and 73 at the storm, 68 and 68 at the roost) and mostly the same nearest ghost ids. The sides stand 3 m apart and clients only get animals within 200 m, so small differences are expected. |
| looks | each side sees the other's body (default, coat 2) |
| leave and rejoin | works; the host drops the player and takes the new one in, with no errors from it |

- **Client logged errors:** clients log 16–86 each. All of them are Netcode "Large serverTick prediction error encountered" warnings. Two or three games on one laptop at 30 fps, with 1–2 km teleports, push the client's tick around, so these aren't game faults. The host logged one error.
- **A real finding: a 1.6 s frame on client 1 at the bat roost** ("[caves] slow frame 1670 ms: ... bat folk 1635"). The bat folk work stalled a joined client's frame on arrival. This is worth a card for the bat folk / cave owner.

**Not checked:**
- **Talking to a folk (A-93):** it needs input, which the overlay doesn't drive.
- **Gear and clothing on the other player (P-28):** the network look the overlay reads carries the body and coat only. A side-by-side shot check would need the client to take shots per stop; this run's client took one (its stop name doesn't change as it follows). Both are for a playtest or a later overlay.

**Tooling for job 50b** (lagged, `-netsim`, after P-31): the same q101.sh with the client's flag added. Before then:
- tpcompare will pair checks by wall clock rather than the last line of each stop. Pairing by last line made one hour comparison look 1.2 h out when it wasn't.
- The client will take a shot at each host stop.

Files (Punchy-wt results): q101run1/ (run 1), q101.out, q101logs/ (host, client1, client2), q101-compare.txt, q101-shots/.

Cost: laptop total $802 (laptop session 0a48ccdb; 1 build, 2 runs).

## Job 51: R-13 row 2, visual ranges by screen size (lod/screen-size d9634f37 vs main 0477dd07), 2026-11-12 (q100.job): within noise except the village, which is +0.2–0.4
**Setup:**
- Profile builds, 1920x1080, uncapped, `-weatherseed 4`, `-body default`, 3 rounds rotated per preset.
- Views:
  - village: `-place HumanVillage`, 22:00;
  - forest: `-place meadow`, 23:00;
  - hilltop: `-place HumanVillage -frame HumanVillage -framing aerial`, noon;
  - flight: 300 m east from the village (3066,-913) at 2 m and 10 m/s, noon.
- Tables from report.py. One branch round at Medium in the village logged a broken GPU timer value (13407615532 ms); it's left out. report.py now drops values over 1000 ms.

| view | High: main | High: branch | vs main | Medium: main | Medium: branch | vs main |
|---|---|---|---|---|---|---|
| village, 22:00 | 17.0, 16.7, 16.8 = 16.85 | 17.4, 17.2, 17.2 = 17.25 | **+0.43** | 13.4, 12.5, 12.6 = 12.85 | 13.4, 12.7 = 13.05 | **+0.22** |
| forest, 23:00 | 15.3, 15.6, 15.4 = 15.45 | 15.3, 15.6, 15.4 = 15.45 | 0.0 | 12.2, 12.2, 12.3 = 12.25 | 12.6, 12.4, 12.3 = 12.45 | +0.2 |
| hilltop, noon | 13.5, 13.6, 14.2 = 13.75 | 13.6, 13.7, 13.1 = 13.45 | −0.3 | 11.2, 11.4, 11.7 = 11.45 | 12.6, 11.5, 11.7 = 11.95 | +0.5 (one round; else +0.15) |
| flight, noon | 16.6, 16.9, 17.3 = 16.95 | 16.6, 16.5, 16.7 = 16.6 | −0.33 | 12.4 ×3 = 12.35 | 12.4, 12.4, 12.3 = 12.35 | 0.0 |

**Pass lines:**
- **High (within noise of main at every view): pass at forest, hilltop and flight. The village is +0.43, and every branch round (17.2–17.4) is above every main round (16.7–17.0).** That's small but consistent: a narrow miss.
- **Medium (branch at or below main): strictly, a miss at village (+0.22), forest (+0.2) and hilltop (+0.15 without its outlier round).** All three are inside this laptop's ±0.3 noise. Only the village repeats the High result.

**Likely cause at the village:** at night, row 2's screen-size ranges let more of the town's effects (flames, chimneys, lanterns' particles, items) stay on further out than main's fixed metres did.
- **Next:** a RenderDoc pair at the village. The branch owner can also lower that class's screen-size threshold, for example with the `-lodscale` tool (Punchy b/bench-lod 9bae987e).

**Verdict:**
- No change at the forest and on the flight.
- The village costs +0.2–0.4 ms.
- Rule 23 holds a merge only for a miss over about 1 ms at Medium, so the profiler would note this, not block on it.

Files (Punchy-wt results): q100.out, q100-*.csv, q100logs/, q100-shots/.

Cost: laptop total $800 (laptop session 0a48ccdb; 2 builds, 48 games).

## -benchcycle validated (q98, q99), 2026-11-12: in-game arm cycling matches separate games
Punchy `b/bench-stress` 84d4c7da. Job 49d's R-12 arms (plain, `-skyoff 1024`, `-skyoff 8192`) were cycled inside one game at job 49's storm-noon view. Segments were 4 s settle plus 15 s measured, 4 rounds rotated, 2 games.

| arm | cycled (8 segments, 2 games) | job 49d (3 separate games) |
|---|---|---|
| plain | 18.6, 18.8, 18.2, 19.1, 18.8, 20.6, 19.2, 19.3 = **19.07** | 19.1 |
| warp off (1024) | 18.0, 18.6, 16.7, 18.5, 17.9, 18.4, 16.5, 18.4 = **17.88** | 17.75 |
| band trial (8192) | 18.6, 19.2, 18.6, 18.8, 18.6, 18.9, 18.7, 18.5 = **18.74** | 18.8 |

- **Same answers as separate games, within 0.15 ms per arm.** That's 24 measurements in two games (about 20 minutes of games), against job 49d's 18 games (about 40).
- **The rest between segments is needed.** Without it (q98), the GPU reached 80 °C after about 3 minutes, and segments jumped to 23–34 ms erratically.
  - With 20 s at 10 fps between segments (q99), it ran at 77–84 °C, but the clock held (about 1,650 MHz) and nothing spiked.
- **A finding for the budgets (rule 23):** separate bench games start a cool GPU (cool() waits until under 65 °C, about 60 s a game). Long play on this laptop sits near 80 °C. Whether that costs frame time in steady play is untested; a 10-minute capped soak would answer it.

**How to use it (job.sh):**
- `CYCLE="label/g.<global>=<value>;...|..."` with one arm; the cycle's arms are reported as `<view>-cycle` rows in report.py.
- Set `export RUNTIMEOUT=900` in the spec for 4-round cycles.
- **It only works for runtime switches.** Shader globals (`g.`), keywords (`k.`), and static fields that aren't readonly (`f.`, for example `f.Punchy.Settings.LightBudget.reachCut=False`).
- A different build, or a launch-time flag, still needs its own game.

Cost: laptop total $787 (laptop session 0a48ccdb; 2 builds, 4 games).

## Job 45i follow-up: the wave field with hardware tessellation (q96, q97), 2026-11-12: works, costs twice the CPU cut
**Setup:**
- Punchy `b/water-rows-fixes` 5e7bfad2. Job 45c's lake swim, 1920x1080, uncapped, `-body default`, 3 rounds rotated per preset.
- Run with job.sh and report.py (q97.job).

**Getting the prototype to run took two more fixes, each found by a run:**
- 25954f2d: the stages now pass their own control-point struct. The vertex input's float3 POSITION was being read as SV_Position.
- 5e7bfad2: in tess mode the CPU cuts 2×2 every cell that cut 8 would cut. A plain cut of 2 halves to 1 one tier out, so q96's tess arm had no sheet at all.
  - q96's "tess" arm therefore measured only the field step and shading: −0.3 (High) and −0.17 (Medium) over off.

**Take 3 (q97):**

| arm | High GPU (vs off) | High sheet indices | Medium GPU (vs off) | Medium sheet |
|---|---|---|---|---|
| off | 19.1 | — | 17.3 | — |
| cuts 4 (today's default) | 19.4 (**+0.3**) | 288–768 | 17.4 (+0.1) | 0 |
| cuts 8 (the old default) | 20.1 (**+0.95**) | 2,500–4,900 | 17.2 (−0.1) | 0 |
| tessellated (CPU 2, the GPU up to 4x more at 8 px a segment) | 21.05 (**+1.9**) | 1,600–2,600 before the GPU divides | 17.25 (−0.05) | 0 |

**Tessellation isn't a win here. It costs twice what cuts 8 does over the same cells (+1.9 against +0.95 at High).**
- The domain stage runs the water's whole vertex work (swell, field and fall reads) for every new point.
- The hull and domain stages add their own overhead on this GPU.
- The CPU cut builds those points once per recut instead. A coarser target (fewer GPU points) would cost less, but it would be giving up exactly the detail tessellation was meant to add.
- **Recommendation:** drop it. Keep the CPU cut: cuts 4 at +0.3 is within High's +1 ms, and cuts 8 at +0.95 is just within it for a High/Ultra "Full" setting. The prototype stays on the branch behind `-waterfieldtess 1` (off by default) in case a different GPU says otherwise.

**At Medium every arm is within noise of off, because no cell is cut at Medium's view and detail (0 indices).** This is job 45i's finding again: Medium already shows only the normals-only form.

**The water shader is now split into includes** (WaterMaterial, WaterDepthPass, WaterForwardPass .hlsl), so a second shader could share it. Water.shader draws exactly as before. The world lane may keep or undo that split when merging.

Files (Punchy-wt results): q96.out, q97.out, q96-*.csv, q97-*.csv, q96logs/, q97logs/, q97-shots/.

Cost: laptop total $784 (laptop session 0a48ccdb; 2 builds plus one stopped, 48 games).

## Jobs 49d and 45j: R-12 band trial, R-10 cluster-variant pricing, 2026-11-11 (q95.sh); and a correction to how I read RenderDoc
**Setup:** Profile builds, 1920x1080, High, uncapped, `-body default`, 3 rounds rotated. Tables from report.py, with stalled rounds counted.

### 49d: R-12 (b/r12-trims c43b5eaf)
| view | plain | `-skyoff 1024` (no warp) | `-skyoff 8192` (no warp read 800 m outside the cloud layer) |
|---|---|---|---|
| storm, night | 19.8, 19.1, 19.6 = **19.5** | 18.8, 19.1, 18.9 = **18.95** (−0.55) | 19.4, 19.5, 19.6 = **19.5** (0.0) |
| storm, noon | 18.9, 19.5, 18.9 = **19.1** | 17.0, 18.2, 18.1 = **17.75** (−1.35) | 18.9, 19.0, 18.5 = **18.8** (−0.3) |

- **The band skip saves at most 0.3 ms at noon, and nothing at night.** The warp's cost isn't in the march's empty strides below the clouds.
- With jobs 49b and 49d, the cheap trims are exhausted. The warp costs what it does where the march is inside or near the cloud.
- **R-12 needs the sky owner's call:**
  - bake the warp into the maps (losing the height lean);
  - make it a High/Ultra feature under rule 23 (the bar there is +1 ms; R-12 is +0.55–1.35);
  - or accept it with the cloud shadow map (job 49c), which pays back 0.75–1.3 ms over forests.

### 45j: R-10 at the town (yaw 201, 22:00)
| arm | GPU ms by round | mean | vs main |
|---|---|---|---|
| main 60edfacb | 15.1, 15.1, 15.1 | **15.1** | |
| R-10 without the cluster variant in creatures, plants, grass, pebbles and temple (b/r10-nocluster a378b7e6) | 15.7, 15.7, 15.3 | **15.55** | +0.45 |
| R-10 (a1cb1899) | 16.1, 16.2, 16.0 | **16.1** | +1.0 |

- **Half of R-10's town cost (+0.55 of +1.0) is the Forward+ cluster variant compiled into those five surface shaders.**
  - It's not the light loop: the reach cut didn't help (job 45h).
  - It's not the light count: budgets 0, 48 and 64 measured the same (job 45b).
  - It's the variant itself: URP's cluster code path in shaders that cover most of the screen.
- **Suggested fix for the light owner:** keep real lights on terrain (main already had the variant there) and on creatures. Grass, pebbles and plants go back to the glow slots for street-light light, as before R-10. They're the bulk of the pixels and get little from a real light's exact falloff. That should recover most of the +0.55. Measure it with this same job.
- **The other +0.45:** RenderDoc frames (one each) show it spread across the opaque pass (+0.5), the low-res effects pass (+0.35, likely the town dome) and the transparents (+0.15). No single draw stands out.

### Correction: RenderDoc differences are about 1:1 with real ms, not 1:3
- Here R-10's frame is +0.8 RenderDoc ms over main against +1.0 ms on the bench. At fall 74 (q92) the fall sheet's transparent pass was +1.0 RenderDoc ms against +1.2 on the bench.
- The ~3x ratio I've been using holds for whole frames: RenderDoc adds a fixed overhead to each of ~3,000 draws. A difference between two captures of the same view mostly cancels that overhead.
- **So my reports since job 45c that said "about 1 ms isn't in any draw" were wrong.** That cost was in the draws: the water sheets' extra pixels. Their RenderDoc deltas should be read as real ms.
- This makes the water findings simpler (no hidden cost outside the draws), and RenderDoc pairs a reliable way to place costs.

Files (Punchy-wt results): q95.out, q95-*.csv, q95logs/, q95-shots/, q95-passes.txt, rd95/*.rdc.

Cost: laptop total $780 (laptop session 0a48ccdb; 2 builds, 27 games, 3 captures).

## Job 45i: the wave field's forms at High and Medium (b/water-rows-fixes f053c7bf), 2026-11-11 (q94.sh): all within noise of off at Medium
**Setup:**
- One Profile build. Job 45c's lake swim, 1920x1080, uncapped, `-body default`, 4 rounds rotated per preset.
- Tables from report.py. Stalled rounds are counted here: 11 of 52 games had a 20–80 s swapchain stall, and their GPU means look normal.

| arm (GPU ms, mean of 4) | High | vs off | Medium | vs off | sheet indices (High / Medium) |
|---|---|---|---|---|---|
| off (`-waterfield 0`) | 18.6 | | 18.0 | | — |
| cuts 4 (default) | 19.05 | +0.4 | 18.05 | **+0.05** | 288–768 / **0** |
| cuts 2 | 18.9 | +0.3 | 17.5 | −0.5 | 0 / 0 |
| normals only | 18.9 | +0.25 | 18.0 | **0.0** | 0 / 0 |
| "tess" | 18.65 | +0.0 | 17.95 | −0.05 | (see below) |

**The tessellation arm wasn't tessellating.**
- Its shader failed to compile (WaterTess.hlsl: the lerp macro's parameter `x` also rewrote `bary.x`), so the game logged a warning and fell back to a plain CPU cut of 2. That arm is a second cuts-2 run.
- Its spread against the cuts-2 arm (High +0.0 against +0.3, Medium −0.05 against −0.5) shows **this view's noise is about ±0.3–0.5 ms**. That's as large as the bar.
- Fixed in 483592ad; re-tested as q96 (the first job.sh spec).

**At Medium the fine sheet is never drawn.** Every game logged "sheet 0 indices": at Medium's view and detail, the screen-size tiers never cut a cell.
- So at Medium every form is the normals-only form: the field steps, and the chunk water takes its slope (fix 1).
- **That costs nothing measurable: +0.05 and 0.0 ms over off, so it passes Medium's +0.3 bar.**
- **R-9 row 7:** on these numbers the wave field can stay on by default, and the Dynamic water setting would only add the switch. Zach should know, though, that **Medium already shows no displacement** on this swim.

**Even at High, cuts 4 cuts very little here:** 288–768 indices, about 50–130 triangles round the swimmer. Cuts 2 cuts nothing at all. So most of what the 45c-era sheet did is already gone at this view, and High's +0.25–0.4 over off is mostly the field's step and shading.
- If Zach liked the wake's look at cuts 4 in play, that was likely with the camera closer than the bench's. Its look should be checked at the normal play camera.

**Rapids, row 6's trim 3 (the flow-anchor loop not unrolled): no gain.** At High: row 5 at 20.7, unrolled 21.45 (+0.75), loop 21.65 (+0.95). The loop is within noise of unrolled. Row 6 stays about +0.75 over row 5 at the rapids (job 45f had +2.1).

**Stalls:** 11 of 52 games stalled, often enough to drag the 1% lows (8–20 fps in those arms). This is worth the swapchain-stall card's attention.

Files (Punchy-wt results): q94.out, q94-*.csv, q94logs/, q94-shots/.

Cost: laptop total $775 (laptop session 0a48ccdb; 1 build, 49 games).

## Job 49c: cloud shadow map prototype (Punchy b/cloud-shadow-map 88ee4c89), 2026-11-11 (q93.sh): saves 0.8–1.3 ms over a forest, nothing in the storm views
**Setup:**
- One Profile build (main 393a9c20 plus the map), 1920x1080, High, uncapped, `-body default`, 3 rounds rotated.
- Arms: on (baked every 2 frames), every1 (`-cloudshadowmapevery 1`), off (`-cloudshadowmap 0`, the per-pixel shadow as main).
- Tables from report.py; a stalled round is in brackets and left out of the mean.

| view | off | on (every 2 frames) | every frame | on vs off | 1% low off / on / every1 |
|---|---|---|---|---|---|
| hive, noon, Partly cloudy (forest and grass) | 19.8, 19.2, 19.9 = **19.6** | 18.6, 18.7, 19.3 = **18.9** | 18.0, 18.4, 18.5 = **18.3** | **−0.75** (every1 −1.3) | 23.8 / 29.9 / 30.3 fps |
| under the storm's shadow (job 49 c) | 15.3, 15.3, 15.0 = 15.2 | 15.5, 15.3, 15.3 = 15.4 | 15.3, 15.1, 15.4 = 15.3 | +0.15 | 45 / 42 / 43 |
| storm at noon (job 49 a) | 18.4, 18.9, 18.6 = 18.6 | 18.6, 19.5, (stalled) = 19.05 | 18.6 ×3 = 18.6 | +0.4 on two rounds, 0 every1 | 30 / 17 (stall) / 32 |

**Over the forest, the map saves 0.75–1.3 ms GPU.** It also lifts the 1% low from 24 to 30 fps, and slow frames drop from 15 to 1–3.
- That view is mostly plants and grass, and every one of their pixels used to work out the cloud shadow itself.
- Baking every frame looks no more expensive than every 2 frames. The difference between them is inside the noise, so the bake itself costs little.

**In the storm views it makes no measurable difference** (+0.15, and ±0.4 with a stall). Those views are mostly sky and distant ground, and much of the ground is at the map's edge or beyond it, where pixels fall back to the per-pixel path.

**Look:** the shots of the same view on and off look the same by eye (q93-shots/hive_off_on.jpg). About 5% of pixels differ by more than 16/255, which is plant and creature motion between separate games, not shadow shapes. Zach should judge a playtest with `-cloudshadowmap 0/1`.

**Verdict:** a clear win wherever surfaces fill the view (the common case), and neutral elsewhere.
- It doesn't fix R-12's cost, which is in the sky march (job 49b), but it pays back more than R-12's +0.6–0.75 over forests.
- **Suggest:** the sky owner reviews it for merge, with every frame as the default, since it costs no more than every 2 frames.

Files (Punchy-wt results): q93.out, q93-*.csv, q93logs/, q93-shots/.

Cost: laptop total $765 (laptop session 0a48ccdb; 1 build, 27 games).

## Bench tooling (Zach 11-11: "script the repeated steps"), for the supervisor
Where a test's time goes on the laptop:
- **Builds:** 20 min with a warm shader cache, 45–55 min cold. Cold happens when the base commit changes, because nearly every shader includes Sky.hlsl.
- **Each game:** about 2 min 10 s, of which only 20 s is measured.
- **Stalls:** about 10–15% of games, each 55–70 s or a lost round.
- **The profiler's own steps:** hand-copied scripts and tables worked out by hand.

**Changes:**
1. **`-benchcycle` (in-game arm cycling)**, staged in Punchy `b/bench-stress` BenchmarkRoute.cs.next.txt.
   - After a stop's settle, one game measures every arm in turn. A setting is a shader global (`g.`), a keyword (`k.`) or a static field (`f.`).
   - Arms are rotated each round, and a stalled segment is measured again.
   - It goes live after the chain now running finishes, so a compile error can't break its builds.
   - Expect jobs whose arms are runtime switches to take about a third to a quarter of the time, with less game-to-game noise.
2. **report.py:** per-arm tables from a job's CSVs: rounds, means, median, CPU, 1% low, the difference from the reference and the pass line. Stalled rounds are left out of the means.
3. **job.sh plus a short spec per job** (lanes/profiler/scripts/example.job), replacing hand-copied q-scripts. `DRY=1` prints the games without running them.
4. **Retry:** a game that measured nothing (stall kill, hang) is run once more instead of losing the round.
5. **Cooldown:** cool() logs its wait to results/cool.log, so its cost can be judged.
6. **watch-queue.sh** skips the profiler session's own commits (`SELF_SESSION`). Before, they woke it about ten times a day.

**For queue order:** jobs on the same base commit, run back to back, avoid cold builds. When the order is otherwise free, the profiler will group them.

**For lanes adding test flags:** make a switch a plain static field, or a shader global the feature reads every frame. A `static readonly` field or a flag read only at start can't be cycled within one game.

## Job 45g follow-up: RenderDoc at fall 74 and the rapids (q92.sh), 2026-11-11
**Setup:** one frame per arm, 1920x1080, High, noon, `-body default`. RenderDoc ms run about 3x real.

| capture | frame | transparent pass | biggest water draws |
|---|---|---|---|
| fall, new (0318b5ee) | 60.3 | 19.3 | fall sheet 7.1; chunk water 2.8, 2.4, 1.6, 1.2 |
| fall, old (9b1cacc1) | 60.4 | 19.3 | fall sheet 7.1; chunk water 2.7, 2.3, 1.6, 1.1 |
| fall, off | 59.1 | 18.3 | (no sheet) chunk water 5.0, 3.7, 3.2, 2.2 |
| rapids, new | 67.2 | 27.2 | player's sheet 10.6; chunk water 6.7, 6.7 |
| rapids, old | 69.6 | 29.7 | player's sheet 11.8; chunk water 7.4, 7.3 |
| rapids, row 5 | 61.6 | 21.8 | player's sheet 7.8; chunk water 5.7, 5.3 |

**Fall:**
- New and old are the same frame. The savings don't touch the fall, and fix 1 costs nothing here; the 45g bench gap between them was noise.
- The fall costs +1.0 RenderDoc ms in the transparent pass, about +0.35 real.
  - The fall's sheet is one 25.5k-index draw at 7.1 RenderDoc ms.
  - The chunk water it covers drops from 14.1 to 8.0.
- The rest of the bench's +1.2 ms GPU isn't in any draw. That's the same unexplained gap as jobs 45c and 45d.
- **Next:** a GPU-timer capture of the whole frame (compute included), or a CPU profile of a fall frame, to find what's outside the draws.

**Rapids:**
- The two trims took row 6's transparent cost from +7.9 to +5.3 RenderDoc ms (about +1.8 real).
- What's left is spread over every water draw: each is 20–35% slower per pixel than on row 5. This view is mostly rapids, so much of it is the standing waves themselves. But row 6's code also made the whole shader bigger, and that can cost every pixel through register pressure.
- **Trim 3** (Punchy `b/water-rows-fixes` f053c7bf): the flow-anchor loop becomes a real loop instead of four inlined copies. It's measured in job 45i's run (q94) at this view, against 0318b5ee and row 5.

**Capture note:** the row-5 capture launch timed out once, after its capture was already taken. The capture was kept.

Files (Punchy-wt results): q92.out, q92-passes.txt, rd92/*.rdc.

## Jobs 49b and 45h: the R-12 and R-10 trims, 2026-11-11 (q90.sh, q91.sh): neither trim helps; both costs located
**Setup:**
- Profile builds, 1920x1080, `-gfx High`, uncapped, `-weatherseed 4`, `-body default`, 3 rounds rotated.

### 49b: R-12 (Punchy b/r12-trims 247d2777, on main 393a9c20), job 49's storm spots
| spot | plain | `-skyoff 1024` (no warp) | 2048 (half-rate march warp) | 4096 (no warp in shadow / sun cover) | 6144 (both) |
|---|---|---|---|---|---|
| storm, night | 19.5, 19.6, 19.3 = **19.45** | 18.5, 18.8, 19.3 = **18.85** | 19.7, 19.3, 19.3 = 19.45 | 19.5, 19.1, 19.6 = 19.4 | 19.4, 19.5, 19.6 = 19.5 |
| storm, noon | 18.1, 18.8, 18.9 = **18.6** | 17.6, 18.1, 17.8 = **17.85** | 18.4, 19.5 (stalled), 19.2 = 19.05 | 18.5, 19.1, 18.9 = 18.85 | 19.0, 18.8, 18.4 = 18.75 |
| storm shadow | 15.2, 15.5, 15.1 = **15.25** | 15.2, 15.0, 15.0 = **15.05** | 15.3, 15.2, 15.4 = 15.3 | 15.2, 15.2, 15.3 = 15.25 | 15.2, 15.3, 15.2 = 15.25 |

- **The warp costs +0.6 (night) and +0.75 (noon) ms GPU where the storm is in view, +0.2 under its shadow.** This matches job 49.
- **Half-rate warp in the march (2048): no saving.** It only thins the fine steps inside the cloud. Most of the march's warp reads must be in its long strides through empty air, which always read afresh.
- **The shadow's and sun cover's warp (4096): no measurable share.** So the per-pixel shadow isn't where R-12's cost is; it's the sky march.
- **Odd but real:** with `-skyoff 1024` the median frame is also lower under the storm's shadow (15.4 against 16.1–16.4 ms), and so is CPU (16.0 against 16.6–16.9) in every round, though GPU is equal. I don't have an explanation yet.
- **Next fix to try:** read the warp only when the march step is within a vertical band round the cloud layer, tested with the unwarped shape map plus a margin. The warp moves the maps sideways (up to ±400 m), not up or down, so a step well below the cloud base or above the tops can skip it. That should catch the long under-base strides of ground-level rays.

### 45h: R-10 (Punchy b/r10-trims a1cb1899, light/forwardplus 1f6c966d + real-light reach cut), job 45e's spot at 22:00
| view | trim (reach cut on) | `-realreach 0` (R-10 as is) | `-floraglowworld 0` | main 60edfacb |
|---|---|---|---|---|
| town (yaw 201) | 16.1, 16.0, 15.9 = **16.0** | 16.0, 15.9, 16.1 = 16.0 | 16.2, 16.0, 16.1 = 16.1 | 15.0, 15.1, 14.9 = **15.0** |
| north | 16.5, 16.6, 16.5 = **16.55** | 16.6, 16.6, 16.6 = 16.6 | 16.5, 16.4, 16.1 = 16.35 | 16.2, 15.8, 16.0 = **16.0** |

- **R-10 is +1.0 ms GPU at the town and +0.55 north on this run.** Job 45e had +0.8 and +0.15; rule 23's bar is +0.3 for a Medium feature.
- **The reach cut changes nothing.** Neither does the plants' island glow. Together with job 45b (no change at light budgets 0, 48 or 64), the per-pixel light loop and the light count are ruled out.
- **What's left:**
  - the shader variant itself: `_CLUSTER_LIGHT_LOOP` compiled into terrain, plants, grass, pebbles, creatures and caves, which also switches URP's own code paths for that keyword;
  - the far lights draw and the town dome;
  - CPU-side Forward+ work showing up as GPU time.
- **Next:**
  - a RenderDoc pair (trim against main) at the town view, to name the draws that grew;
  - a build of R-10 without the `_CLUSTER_LIGHT_LOOP` multi_compile in the surface shaders (the real lights off, everything else on), to price the variant alone.
- **The light-system owner may know URP's Forward+ variant costs better than the profiler.** Supervisor: worth asking them in parallel.

Files (Punchy-wt results): q90.out, q90-*.csv, q90logs/; q91.out, q91-*.csv, q91logs/, q91-shots/.

Cost: laptop total $755 (laptop session 0a48ccdb; 2 builds plus one over the old 50-minute cap, 69 games).

## Job 45g: R-9 rows 4-6 with the wave field savings (b/water-rows-fixes 0318b5ee), 2026-11-11 (q89.sh): better, none passes yet
**Setup:**
- Three main arms:
  - **old:** water/deform 9b1cacc1;
  - **new:** Punchy `b/water-rows-fixes` 0318b5ee, which has the savings, fix 1, cuts 4 and 30 Hz as defaults, and row 6's two trims;
  - **off:** new with `-waterfield 0`.
- At the rapids only, a fourth arm, **row5:** 2856a634.
- Profile builds, 1920x1080, High, uncapped, noon, Clear, `-body default`, 4 rounds rotated.
- Three games stalled and were killed after 150 s of quiet log (swim new r1, fall off r4, rapids old r1). Their arms have 3 rounds.

| view | arm | GPU ms by round | mean GPU | vs reference | before the savings |
|---|---|---|---|---|---|
| swim (job 45c) | new | —, 18.6, 18.7, 19.4 | **18.9** | **+0.4 over off** (bar +0.3) | old 20.0, 19.1, 20.8, 22.6 = 20.6: +2.1 over off |
| | off | 18.2, 18.3, 18.5, 19.1 | 18.5 | | |
| fall 74 (job 45d) | new | 18.2, 18.3, 18.1, 17.9 | **18.1** | **+1.2 over off** (bar +0.3) | old 18.1, 17.9, 18.0, 17.5 = 17.9: +0.95 over off |
| | off | 17.0, 17.3, 16.5, — | 16.9 | | |
| rapids (job 45f) | new | 23.2, 21.4, 21.8, 21.9 | **22.1** | **+1.0 over row5** (bar +0.2) | old —, 22.9, 22.5, 23.1 = 22.8: +1.7 over row5 |
| | row5 | 20.8, 20.9, 22.0 (stalled), 20.7 | 21.1 | | |

**Swim (row 4): the savings remove about 80% of the field's cost.** It's +2.1 ms down to +0.4, one tenth over the bar and inside the overlap of the rounds:
- new 18.6–19.4, off 18.2–19.1.
- After Zach's restart (q86) the same comparison was +0.35, so it's consistently a hair over.
- Median frame: new 23.3–23.9 ms; off 21.0–21.8 in three rounds and 23.9 in one. The off arm's frames are spikier (its CPU mean is as high as new's, 24.1 against 24.2), so I wouldn't read the median gap as the field's cost without a CPU profile.

**Fall (row 5): no better, and about 0.25 worse than old.**
- The savings (sleep, culling, cuts, 30 Hz) are all about the player's field. The fall's sheet is its own (WaterPatchSystem.Falls) and its own budget.
- The likely extra is fix 1: the field's slope now shades the chunk water over the whole 32 m square round the player, and at this spot the player stands by the plunge pool.
- **Next:** a RenderDoc pair (new vs old) at this view to confirm, and to see whether the fall sheet's 25k-index draw can be cut further (its Detail budget is 32k).

**Rapids (row 6): the two trims took about 40% off row 6's cost.** It's +1.7 down to +1.0 over row 5 (job 45f measured +2.1 on its own build). What's left:
- the standing waves on rapids pixels (the feature itself);
- the flow patterns read about the camera anchor (two reads when the camera is within 2–5 m of a 64 m grid line).
- **Next:** a RenderDoc pair (new vs row5) to split those. A further trim would be to read the flow patterns once (no anchor cross-fade) beyond ~100 m, where the zigzag error the anchor fixes can't be seen.

**Not changed:** the visible look of rows 5 and 6 is unchanged apart from fix 1 and the lake shore foam going back to one read, which matches its look before row 6. Shots are in q89-shots/.

**For the supervisor:**
- The branch is ready for the world lane to look at; it is better than water/deform on all three views.
- None of the three meets its bar yet, so it shouldn't merge on a PASS. The profiler continues with the RenderDoc pairs above unless the supervisor wants to relax the swim bar (+0.4 against +0.3, inside the noise).

Files (Punchy-wt results): q89.out, q89-*.csv, q89logs/, q89-shots/.

Cost: laptop total $745 (laptop session 0a48ccdb; 3 builds, 40 games).

## Job 45e: R-10 after merging main (light/forwardplus 1f6c966d vs main 60edfacb), 2026-11-11 (q88.sh): north PASS, town FAIL
**Setup:**
- Profile builds, 1920x1080, `-gfx High`, uncapped, `-weatherseed 4`, Clear, 22:00, `-body default`, default light budget.
- A fresh game per run, 4 rounds ABBA.
- Spot `-benchspot 2988.8,-920`, facing north (yaw 0) and yaw 201. The Ember Forest isn't visible from this spot (as in job 45b), so yaw 201 looks over the lamp-lit town instead.

| view | arm | GPU ms by round | mean GPU | mean median frame | mean CPU |
|---|---|---|---|---|---|
| north | branch | 16.4, 16.4, 16.0, 16.2 | 16.25 | 16.45 | 17.1 |
| | main | 16.1, 16.2, 16.0, 16.1 | 16.1 | 16.35 | 17.0 |
| town (yaw 201) | branch | 15.8, 15.8, 16.2, 16.1 | **16.0** | 16.9 | 17.4 |
| | main | 15.1, 15.3, 14.9, 15.4 | **15.2** | 16.5 | 17.1 |

**Pass lines (branch <= +0.5 ms GPU over main):**
- **North: +0.15, PASS.**
- **Town: +0.8, FAIL.** Every branch round (15.8–16.2) is above every main round (14.9–15.4), so it's real. Median frame is +0.4 ms and CPU +0.3.

**What it means:**
- Rebasing removed the north miss (it was +0.8 in 45b, which came from the old base).
- The town view's cost is R-10's own. In job 45b it was +1.05 against its base there, and its light-budget flags (0, 48, 64) and `-townglow 0` didn't change it.
- So the cost isn't the number of lights. It's something R-10 does per pixel or per draw whenever the town is in view. The candidates are the Glow.hlsl changes read by Terrain, Flora, Grass, Pebbles, Creature and Cave, the far lights draw, and the town dome.
- The profiler is attempting a fix next (Zach 11-11: "attempt fixes that can optimize the other failing cards").

Files (Punchy-wt results): q88.out, q88-*.csv, q88logs/, q88-shots/.

Cost: laptop total $742 (laptop session 0a48ccdb; 1 build, 16 games).

## Note for the supervisor (2026-11-11): fixes for the failing cards, and help wanted on R-12
Zach asked the profiler to attempt fixes for the failing cards, and to ask the supervisor for help where needed.

**R-9 rows 4-6** (jobs 45c, 45d, 45f): Punchy `b/water-rows-fixes` 0318b5ee, on water/deform 9b1cacc1. It has:
- the wave field savings;
- fix 1;
- cuts 4 and 30 Hz as defaults;
- two trims of row 6's per-pixel cost:
  - the shore foam's second read only on rivers;
  - the flow-anchor hand-over band narrowed to 2-5 m.

It's measured as Job 45g (q89.sh). If it passes, the world lane can merge it into water/deform. **Please card that hand-off once 45g reports.**

**R-12** (job 49 FAIL, +0.45 to +1.1 ms): trial bits on Punchy `b/r12-trims` 247d2777, measured as Job 49b (q90.sh):
- a half-rate warp read in the march;
- a bit that prices the cloud shadow's share.

**Help wanted:** a fix that brings R-12 near the +0.1 ms bar probably needs a design call from the sky owner. The warp is a dependent 3D read before every map read:
- in each march step;
- in every surface's per-pixel PunchyCloudShadow (terrain, flora, grass, water, creatures and more).

The real saving would be to bake the warp into the 256x256 weather and cloud maps (a render-only warped copy, rebuilt when the maps rebuild), so no shader reads it at all. That drops the warp's height lean (the "leaning tower" rim), unless the march keeps its own read.

Also, part of R-12's cost may be the thinner rain itself: the rain is now see-through, so cloud marches that used to stop behind the rain now run longer. That would be the price of the look, not waste.

**Please assign the bake (or a decision on the bar) to whoever owns the sky.**

**R-10:** job 45e (the merge with main) is measuring now; no change attempted until it reports.

## Job 49: R-12 cloud warp and rain (#251), 2026-11-11 (q87.sh): FAIL at every spot (+0.45 to +1.1 ms GPU against <= +0.1)
**Setup:**
- Three arms:
  - **main:** origin/main 60edfacb;
  - **warp off:** the same build with `-skyoff 1024`;
  - **before:** 739cdff7, before R-12.
- Profile builds, 1920x1080, `-gfx High`, uncapped, `-weatherseed 4`, `-body default`, a fresh game per run.
- 4 rounds, with the arm order rotated each round. Each spot measured by the bench's "here" stop (20 s).
- **New bench flag:** `-benchweatherat x,z` (Punchy b/bench-stress a0e26c92) forces `-benchweather`'s preset at a given point instead of over the player. The logs confirm "Weather: forced Storm at 5489,-897 (held)".

**Spots:**
- **stormnight / stormnoon:** card spot (a). `-goto 1489,-897`, shotcam 1489,88,-897 -> 1889,98,-897, Storm forced at (5489,-897), at 22:00 and 12:00. The storm and its rain shaft are in the middle of the view.
- **shadow:** card spot (c). Shotcam 1489,30,-897 -> 1889,25,-600, Storm forced at (1700,-1900), at 12:00.
- **rain:** Rain forced over the player at `-goto 1489,-897`, noon, eye level.
  - This stands in for the lone-oak spot. Its camera line (w133-flora.txt) isn't in the repo or the coordination files.
  - World lane: please paste the oak's shotcam line here if that view is still wanted.

| spot | GPU main | GPU warp off | GPU before | median frame main / warp off / before | main − before GPU | warp's share (main − warp off) |
|---|---|---|---|---|---|---|
| stormnight | 18.5, 18.9, 18.6, 18.2 = **18.55** | 17.5, 17.6, 17.6, 18.2 = 17.7 | 17.5, 17.6, 17.5, 17.4 = **17.5** | 21.7 / 21.1 / 20.8 | **+1.05** | +0.8 |
| stormnoon | 17.9, 18.2, 18.1, 18.4 = **18.15** | 17.6, 17.6, 17.5, (18.4 stalled) = 17.6 | 17.1, 17.1, 16.9, 17.1 = **17.05** | 20.3 / 20.6 / 20.2 | **+1.1** | +0.55 |
| shadow | 15.0, 15.0, 15.1, 15.0 = **15.0** | 15.1, 14.6, 14.8, 14.7 = 14.8 | 14.6, 14.5, 14.5, 14.4 = **14.5** | 15.75 / 15.1 / 15.0 | **+0.5** | +0.2 |
| rain | 13.3, 13.4, 13.2, 13.3 = **13.3** | 13.2, 13.1, 13.2, 13.3 = 13.2 | 12.9, 12.8, 12.8, 12.9 = **12.85** | 14.5 / 14.4 / 14.35 | **+0.45** | +0.1 |

**FAIL: R-12 costs +0.45 to +1.1 ms GPU against the <= +0.1 bar.**
- At every spot, every main round is above every before round, so this isn't noise.
- Frame time follows: +0.85 ms median at stormnight and +0.75 at shadow. At stormnoon and rain the frame is CPU-bound and moves +0.1 or less.

**The warp is most of it where a storm is in view:**
- +0.8 ms at night and +0.55 at noon, measured as main against `-skyoff 1024` on the same build.
- What's left over before (warp off against before) is +0.2–0.45 ms. That's the rest of R-12: the warp sample per rain step, which it takes in all weather, plus the extra noise in cloud shadow and sun cover.
- I haven't checked whether `-skyoff 1024` also turns off the extra samples in the shadow and sun-cover helpers, or only the sky's map reads. If it only covers the sky, the warp's real share is larger than this column shows.

**Rain spot:** +0.45 ms, of which the warp is only +0.1. So the per-pixel cost there is mostly the rain march's new warp sample and the creature, ground and mist shaders' extra cloud-shadow noise.

**Suggested fix directions (for the fix branch the card calls for):**
- Take the warp sample once per pixel or per ray, not once per rain step.
- Skip it where there's no weather volume along the ray (clear sky, outside the shaft).
- Drop the per-pixel cloud-shadow noise in Creature, Cave, Colossus and mist for a per-vertex or a low-resolution shadow map read.

**Visual check:** rain over near ground shows as thin streaks with the land visible through them; there is no grey wall (shots rain-*, shadow-*).

**Stalls:** 6 of 48 games had a 55–69 s swapchain stall inside the stop, and one had a 6 s stall. They were spread across arms. The one inflated reading (stormnoon warp off r4, CPU 26.3) is excluded from that mean.

**Build note:** the first build of 60edfacb hung in Burst AOT until the 50-minute timeout. The cause was leftover `Assets/Resources/PerformanceTestRun*` files in the main checkout, as before. Deleting them fixed it.

Files (Punchy-wt results): q87.out, q87-*.csv, q87logs/, q87-shots/.

Cost: laptop total $739 (laptop session 0a48ccdb; 2 builds plus one timed-out build, 48 games).

## Job 48: A-99 creature extras by screen size (#250), main be98cde1 vs 739cdff7, 2026-11-11 (q85.sh): PASS
**Setup:**
- Profile builds, 1920x1080, `-gfx High`, uncapped, `-weatherseed 4`, Clear, `-body default`, a fresh game per run.
- 4 rounds alternating (ABBA x2). Each spot measured by the bench's "here" stop (20 s, after a 10 s settle).
- Run after Zach's restart of the laptop.

| spot | arm | GPU ms by round | mean GPU | mean median frame | mean CPU |
|---|---|---|---|---|---|
| hive (`-goto -1500,-995`, noon) | before | 16.9, 16.9, 17.3, 17.0 | 17.0 | 21.0 | 21.2 |
| | after | 17.0, 17.2, 16.9, 17.8 | 17.2 | 21.0 | 21.25 |
| night (`-place HumanVillage`, 23:00) | before | 15.3, 14.6, 14.6, 14.7 | 14.8 | 18.1 | 18.4 |
| | after | 14.9, 14.8, 14.6, 14.7 | 14.75 | 18.1 | 18.25 |
| tundra (`-place Tundra`, noon) | before | 13.4, 13.4, 13.4, 13.2 | 13.35 | 16.3 | 16.45 |
| | after | 13.1, 13.0, 13.2, 13.0 | 13.1 | 15.45 | 15.8 |
| roost (`-goto -1149,1219`, noon) | before | 14.6, 14.4, 14.6, 14.6 | 14.55 | 18.5 | 19.65 |
| | after | 14.8, 15.4, 14.4, 14.8 | 14.85 | 18.4 | 19.45 |

**Pass: frame ms within noise of the before arm at every spot.**
- Hive, night and roost: median frame within 0.1 ms. The GPU means differ by 0.2–0.3 ms, each due to one round (hive after r4 17.8, roost after r2 15.4); that is under the laptop's ~0.7 ms GPU noise when frames are CPU-bound.
- **Tundra is faster after: −0.85 ms median frame and −0.65 ms CPU, in every round.** Each after round (15.3–15.6) is below every before round (16.1–16.6). The spot has traces and breath, so this is probably the screen-size cut doing its job.
- No game logged "restored body". No crash. One game (tundra after, r3) took about 3 minutes longer to finish, but its measured numbers match the other after rounds.

Files (Punchy-wt results): q85.out, q85-*.csv, q85logs/, q85-shots/.

Cost: laptop total $736 (laptop session 0a48ccdb; 2 builds, 32 games; includes the post-restart check).

## Wave field fix 1: the field shades the chunk water over its whole square (Zach, 2026-11-11; q84.sh; b/fix-waterfield-step 17ec2216)
**Why:** at cuts 4 the fine sheet only covers a few metres around the player. So the a9db11d7 switch ("no ring ripples
where the field fully covers") left white ring ripples over most of the wake, and Zach saw them in every arm.

**The change:**
- The field's slope now shades all water in its 32 m square, fading over the outer 3 m, and the ring ripples and field foam
  are left out across it.
- The sheet still moves near the player. The chunk water beyond only takes the field's light.
- Cave water is untouched. With no field (hidden, `-waterfield 0`) nothing changes.
- `-waterfieldripples 1` keeps the old look.

**Look (shots in Punchy-wt results/q84-shots, old-vs-fix1-crop.png):**
- The white rings and foam blobs are gone. The wake reads as one continuous V back from the swimmer.
- Its pale arms are the field's slopes reflecting the sky, drawn 2.5x steeper than the displacement, not foam. That factor
  is a one-line tune if they read too bright; for Zach to judge in motion with Profile-17ec221.

**Cost (cuts 4, 30 Hz, swim at 488,-1144, default body):**
| arm | RenderDoc frame | transparent | bench GPU (2 rounds) |
|---|---|---|---|
| old look | 60.95 | 18.30 | 19.6, 18.1 |
| fix 1 | 61.31 | 18.58 | 18.4, 18.4 |
| field off | 60.07 | 17.66 | 18.4, 18.0 |

- **Fix 1 costs about +0.3 RenderDoc ms over the old look,** roughly +0.1 ms real. That's the chunk water reading the field's
  slope: 5 texture reads a pixel inside the square.
- **The whole field is about +1.2 RenderDoc ms over off, roughly +0.4 ms real.** Job 45c measured +1.6 ms on the bench.

**For R-9 (water lane):** take b/fix-waterfield-step 17ec2216 rather than a9db11d7.

**After a fresh boot (Zach restarted the laptop 11-11 01:53; q86.sh, same build and arms, 2 rounds):**
| arm | bench GPU before → after | median frame after | RenderDoc frame after |
|---|---|---|---|
| old look | 18.85 → 18.45 | 23.0 | 62.02 |
| fix 1 | 18.4 → 18.1 | 22.85 | 61.44 |
| field off | 18.2 → 17.75 | 23.4 | 61.23 |

- **Every arm is 0.3–0.4 ms GPU faster after the boot.** A mild drift over the long session, the same for every arm.
- **The differences between arms are unchanged.** Fix 1 is about +0.35 ms GPU over off on the bench, and +0.2 RenderDoc ms
  (under 0.1 ms real).
- **Median frame time is not worse with the field:** fix 1 is 22.85 against 23.4 off.
- So with fix 1 at cuts 4 and 30 Hz, the field is effectively free in frame time on the laptop.


## Wave field: 30/20 Hz fixed, displacement only (Zach, 2026-11-11; q82.sh, q83.sh; b/fix-waterfield-step)
**Changes on the experiment branch:**
- **96c1425a:** a move no longer forces its own step; the shift waits for the next scheduled one, and the shaders read the
  field by the corner its texels hold. So 30 and 20 Hz step at their rate.
- **afa70c25:** the field's 5 s log now counts every frame. It ran only on stepping frames, which doubled its window at 20 Hz.
- **a9db11d7:** where the field fully covers, no swimmer ring ripples are worked out and the field adds no foam; the
  displacement alone shows the wake (`-waterfieldripples 1`: as before). The rings carry on toward the square's edge and
  beyond it.

**Zach's look calls:**
- He saw no difference with cuts 4 and 30 Hz (and 20 Hz) in play.
- He prefers displacement only, with no white ring decal or field foam where the field covers.

**q82, swim (default body, 3 rounds, GPU ms):**
| arm | mean |
|---|---|
| base | 18.8 |
| sleep + cull | 18.8 |
| + cuts 4 | 17.8 |
| + 30 Hz | 18.7 |
| + 20 Hz | 18.9 |
| + cuts 4 + 30 Hz | 18.4 |
| + cuts 4 + 20 Hz | 18.4 |
| off | 17.9 |

- Cuts 4 is the only saving clearly above the noise, about −1 ms.
- 30 and 20 Hz save at most the compute's share, about 0.2–0.3 ms, which is under the noise here.
- The swims are CPU-bound (median frame ~23 ms against GPU ~18.5), so the laptop GPU's clock moves and per-frame GPU ms
  differences under ~0.7 ms aren't reliable. RenderDoc settles them.

**q83, cuts 4 at 30 Hz:**
- **Step rate:** the log confirms 150 steps per 5 s at 30 Hz.

| | bench GPU (3 rounds) | median frame | RenderDoc frame | water pass | fine sheet draw |
|---|---|---|---|---|---|
| old ripples and foam | 18.6 | 23.2 | 59.74 | 17.67 | 4.16 (768 indices) |
| displacement only | 18.7 | 22.3 | 59.91 | 17.63 | 4.21 |
| field off | 17.8 | 22.6 | 59.01 | 16.61 | — |

- **Displacement only costs the same as the old ripples on the GPU.** With one swimmer, the ring loop ran only near it.
  It's a look choice, not a saving.
- **At cuts 4 and 30 Hz the whole field costs about +1.0 RenderDoc ms, roughly +0.3 ms real.** That's down from job 45c's
  +1.6 ms and at the +0.3 bar.
- **Suggested for R-9 (water lane):** take cuts 4, 30 Hz, the shift fix, idle sleep, per-group culling and displacement only
  from b/fix-waterfield-step a9db11d7. All but the look change keep their flags for A/B.
- **Stalls and hitches in these swims:** 0–2 frames over 50 ms per 10 s run; the big ones are ~530 ms swapchain waits
  (job 44), not streaming. A steadier swim test (a 30 s settle, then 30 s of swimming inside the lake) is offered to Zach.

**Bench fix:** every bench and RenderDoc launch now passes `-body default` (b/bench-stress 1a4c0c4b). Zach's horse, saved in
the PunchyBench player prefs, had come into q82's first games and q83's first capture; both were rerun.

Files (Punchy-wt results): q82.out, q82-*.csv, q83.out, q83rd.out, q83-*.csv, rd83/, q83-passes.txt, q8[23]logs/.

## Wave field savings, one at a time and in pairs (Zach, 2026-11-10; q81.sh, b/fix-waterfield-step d7f0f975)
**Setup:**
- The experiment branch is water/deform 24459300 (R-9 row 4, job 45c's build) plus four changes, each with a launch flag:
  - idle sleep;
  - per-group source culling (exact, same output);
  - `-waterfieldcuts` (the finest cut);
  - `-waterfieldhz` (the step rate, with damping and decay rescaled per second).
- One Profile build. 1920x1080, `-gfx High`, noon, Clear. 2 rounds per arm, the second reversed. The noise between rounds is
  about ±0.4 ms GPU.

**Swim (job 45c's lake swim; one swimmer, about 2 sources a step):**
| arm | GPU ms (r1, r2) | mean | vs base |
|---|---|---|---|
| base (45c's behaviour) | 18.8, 19.6 | 19.2 | — |
| cull | 19.4, 18.7 | 19.05 | −0.15 |
| cuts 4 | 18.4, 18.5 | 18.45 | **−0.75** |
| 30 Hz | 19.1, 18.9 | 19.0 | −0.2 |
| cull + cuts 4 | 18.4, 18.7 | 18.55 | −0.65 |
| cull + 30 Hz | 18.9, 19.2 | 19.05 | −0.15 |
| cuts 4 + 30 Hz | 19.0, 18.7 | 18.85 | −0.35 |
| all three | 17.9, 18.8 | 18.35 | **−0.85** |
| no step (sheet drawn flat, no compute) | 18.9, 18.7 | 18.8 | −0.4 |
| field off | 18.2, 17.8 | 18.0 | −1.2 |

- **The compute step is about 0.4 ms of the field's 1.2 ms** (no step against base). So cull and 30 Hz can only save from that
  0.4. Culling does nothing with 2 sources; it pays off with many creatures in the water.
- **Cuts 4 is the big saving.** The sheet goes from about 4,990 indices to 768: tier 0 cuts 4, the next tier 2, and beyond
  that the chunk water. That's −0.75 ms, leaving it about 0.45 over off.
- **Pairs add up within the noise.** All three together are about +0.35 over off, against +1.2 today.
- **30 Hz doesn't halve the steps while moving.** The log shows 184–232 steps per 5 s against 300 at 60 Hz (150 expected),
  because StepField forces a step whenever the square shifts, and a swimmer shifts it almost every frame.
  - Fix: carry the shift into the next scheduled step instead of forcing one, or shift with a cheap copy.
- **Sleep is untested.** The idle view (job 43's lake shore) wasn't idle: creatures came into the water, 0.3–1.6 sources a
  step, so the field never slept. Those games also stalled heavily; the new 150 s watchdog killed both sleep + cull games.
  The idle numbers are not usable.
  - Next: an idle view with nothing in the water (the field's log shows 0 sources), or the swim stop with the swimmer
    leaving the water.

**Look:** cuts 4 and 30 Hz need playtesting in motion; that's Zach's call. The build is Punchy/Builds/Profile-d7f0f97, and the
flags work in normal play: for example `-waterfieldcuts 4 -waterfieldhz 30`.

Files (Punchy-wt results): q81.out, q81-*.csv, q81logs/, q81-shots/.

## Jobs 45d and 45f: R-9 rows 5 and 6 (water/deform 2856a634 and 9b1cacc1), 2026-11-10 (q80.sh): both FAIL
**Setup:**
- Profile builds, 1920x1080, `-gfx High`, uncapped, noon, Clear, a fresh game per run.
- `-goto -2167,3,3691`, then the card's `-shotcam` views, measured by the bench's "here" stop (20 s).
- 4 rounds alternating. One RenderDoc frame per arm.
- The shots show fall 74, the plunge pool and the rapids as the cards describe.

### 45d: the fall sheet (row 5), field on vs `-waterfield 0`: FAIL (+0.65 ms GPU against <= +0.3)
| arm | GPU ms by round | mean GPU | median frame | CPU |
|---|---|---|---|---|
| on | 17.4, 17.3, 17.5, 17.7 | 17.5 | 20.0 | 21.1 |
| off | 16.7, 17.1, 16.6, 16.9 | 16.8 | 19.35 | 20.1 |

- **The cost:** +0.65 ms GPU and +1.0 ms CPU. Every on round is above every off round.
- **RenderDoc (frame 54.7 off, 55.7 on):** the difference is all in DrawTransparentObjects, 14.5 to 15.5.
  - The fall's fine sheet is one 25,536-index draw at 5.3 RenderDoc ms.
  - The chunk water it covers drops: the 8,580-index draw from 3.6 to 2.0, and the 11,640-index draw from 2.8 to 1.7.
  - Net +1.0 RenderDoc ms, about +0.35 ms real.
- **The rest of the gap** (bench +0.65) is outside the draws again, like job 45c's ~1 ms. The CPU is up 1.0 ms here too.
- The profiler's experiment b/fix-waterfield-step (below, q81) prices the field's compute, which should show how much of this
  is the step.

### 45f: rapids whitewater (row 6) vs row 5: FAIL (about +2.1 ms GPU against <= +0.2)
| view / arm | GPU ms by round | mean GPU | median frame | CPU |
|---|---|---|---|---|
| rapids, row 6 | —, 22.5, —, 23.1 | 22.8 | 23.55 | 25.65 |
| rapids, row 5 | 20.6, 20.9, 20.6, 20.5 | 20.65 | 21.5 | 23.35 |
| band (6 m from x = -2176), row 6 | 22.5, 22.5, 23.5, 22.8 | 22.8 | 23.4 | 27.9 |
| band, row 5 | 21.0, 20.5, 20.6, 20.6 | 20.7 | 21.9 | 23.6 |

- **Cost: +2.15 ms GPU at the rapids and +2.1 in the handover band.**
- **The double read in the band costs nothing measurable.** Band and rapids match in each arm.
- **CPU:** row 6's CPU is +2.3 to +4.3 ms. But three of its rounds stalled while measuring, which inflates CPU, so I'd only
  trust the GPU numbers.

**RenderDoc, rapids (frame 60.5 row 5, 68.7 row 6):**
- DrawTransparentObjects goes 21.5 to 29.6 RenderDoc ms (+8.1, about +2.7 ms real). Opaque and prepass are unchanged.
- Same meshes and index counts, but every water draw in view costs 40–50% more per pixel:
  - the fine sheet (26,022 indices): 7.7 to 11.5;
  - the chunk water (8,580 indices): 5.5 to 7.5;
  - the chunk water (4,944 indices): 5.3 to 7.5.
- **So the row 6 shader work is paid wherever water is drawn, not just on the rapids' pixels.** Probably the flow ripple and
  streak reads about the camera anchor, and the sines, aren't masked to rapids. That's a guess from the even spread across
  draws; I haven't read the shader.
- **Suggested fix:** branch the row 6 work on the rapids amount per vertex or pixel (skip it where it's 0), or put it under
  a keyword that only the rapids' quads use.

**Stalls:**
- The swapchain wait hit row 6 games far more than row 5: 5 of 8 row 6 games had a stall of 53 s or more (one more had an
  11 s frame), against 1 of 8 for row 5.
- Two row 6 rapids rounds (1 and 3) were lost: they stalled until the old 900 s cap. Since then, lib.sh kills a game after
  150 s of quiet log and caps a game at 420 s (Punchy b/bench-stress 902acf05).
- More GPU work per frame may make the stall more likely. That's a guess, but worth knowing for the stall card.

Files (Punchy-wt results): q80.out, q80-d-*.csv, q80-f-*.csv, q80logs/, q80-shots/, rd80/*.rdc, q80-passes.txt.

Cost: these jobs about $4 (laptop session 0a48ccdb; 2 builds, 24 games, 4 captures); laptop total $718.

## Job 45c: R-9 row 4 water field re-run (water/deform 24459300), 2026-11-10 (q79.sh): FAIL (+1.6 ms GPU against <= +0.3)
**Setup:**
- Job 45's spot and swim: `-goto 488,-1144`, swimming at y 9.2, then east 40 m at 4 m/s.
- Profile build, 1920x1080, `-gfx High`, uncapped, noon, Clear, a fresh game per run.
- Field on vs `-waterfield 0`, 4 rounds alternating. One RenderDoc frame per arm.

| arm | GPU ms by round | mean GPU | median frame | CPU |
|---|---|---|---|---|
| field on | 19.2, 18.8, 20.0, 19.4 | 19.35 | 23.1 | 24.05 |
| `-waterfield 0` | 17.8, 17.5, 18.0, 17.8 | 17.8 | 22.35 | 23.2 |

- **The cost:** on costs **+1.6 ms GPU** (down from job 45's +3.7) and +0.9 ms CPU (down from +4.7). The median frame is +0.75.
- **Rounds:** every on round is above every off round. Round 2 on had a 58.8 s stall while settling, before measuring.

**RenderDoc (one frame each, RenderDoc ms; about 3x the real GPU ms here):**
- The whole frame is 59.7 off and 60.9 on (+1.2). All of that is DrawTransparentObjects, 17.2 to 18.4.
- **The fine sheet:** one 4,944-index draw at **8.7 RenderDoc ms.** It's small in triangles, but it covers the water right in front
  of the camera, so its cost is pixels: the field-normal water shading per pixel.
- **The chunk water under it:** the 23,844-index draw falls from 10.0 to 2.4 RenderDoc ms, because it clips out where the sheet
  covers it.
- **Net:** about +1.1 RenderDoc ms, roughly +0.4 ms real.
- **The rest of the bench gap,** about 1 ms, isn't in any drawing pass, and my pass tool lists no compute dispatches. The
  likeliest place is WaterField.compute's step: 60 steps a second on a 256x256 field, catching up a few steps a frame at
  ~45 fps. That's not verified.

**For R-9 row 4 (world lane):**
1. **Price the compute step.** For example, a run with the field's step off but the sheet drawn, if there's a switch for it,
   or a RenderDoc frame with compute shown, or the Profiler's GPU timeline.
2. **The sheet's pixel shader.** It costs about 15% more per pixel than the chunk water it replaces. A cheaper normal from the
   field (fewer taps), or a smaller square at High, would cut it.
3. **Indices:** 4,944 sheet indices here, not the 8,064 in the card. The sheet is already lean in triangles.

Files (Punchy-wt results): q79.out, q79-on.csv, q79-off.csv, q79logs/, q79-shots/, rd79/*.rdc, q79-passes.txt.

Cost: this job about $3 (laptop session 0a48ccdb; 1 build, 8 games, 2 captures); laptop total $711.

## SSAO on vs off in a cave and in town (Zach, 2026-11-10; q78.sh)
**Setup:**
- Main 33db029c (+ b/bench-lod 9bae987e, which only adds -lodscale), Profile build.
- New runner switch `-benchnossao` (Punchy b/bench-stress 34abe6ac). It switches off PC_Renderer's ScreenSpaceAmbientOcclusion
  feature.
- 1920x1080, `-gfx High`, uncapped, noon, Clear, a fresh game per run, 4 rounds alternating.

| | median frame ms | CPU ms | GPU ms (bench) |
|---|---|---|---|
| cave, SSAO on | 9.25 | 9.2 | 3.7 |
| cave, SSAO off | 8.1 (−1.2) | 8.2 (−1.0) | 3.2 (−0.5) |
| town, SSAO on | 18.15 | 18.3 | 14.9 |
| town, SSAO off | 16.3 (−1.9) | 16.5 (−1.8) | 15.5 (+0.6) |

All four rounds agree within 0.2 ms.

**What it looks like** (shot pairs and difference images ×10 in Punchy-wt results/q78-shots):
- **Cave:** no visible effect. The mean change is 0.3 of 255, and 0.4% of pixels change by more than 4 levels, mostly swaying
  plants and a creature that moved. The cave's look is lantern and glow light, and AO seems to have nothing to darken there.
  That's an inference.
- **Town:** real contact shading under every bush, cactus, post and the player where they meet the ground, and in building
  creases. 14% of pixels change by more than 4 levels.

**RenderDoc, town, on vs off:**
- With SSAO off, the SSAO pass (1.5 RenderDoc ms) goes. The prepass stays, but drops from DepthNormals (14.7) to DepthOnly
  (13.8), with the same 1,521 draws.
- So the GPU saves about 2.4 RenderDoc ms, about 0.8 ms real.
- The bench's GPU +0.6 in town is in a CPU-bound frame, so I trust the capture there.
- **About 1.8 ms of the saving is CPU, not yet explained.** Candidates: the DepthNormals prepass costing more to submit than
  depth-only, and URP's SSAO setup on the CPU. A CPU profile on vs off would tell; about 15 minutes with this build.

**Options for the supervisor:**
1. Switch SSAO off underground (CaveSystem.Underground), about −1.2 ms in caves with nothing visible lost.
2. Make SSAO a graphics setting, off at Low and Medium; on the surface it's a real look for about 1.9 ms on the laptop.
3. Profile the CPU side first; there may be a cheap fix that keeps the look.

## Note, 2026-11-10 16:05: is the sky drawn in caves? (Zach's question; for W-135)
**Answer: yes, but it costs almost nothing there.**

**Setup:**
- Main ef393625, Profile build, 1920x1080, `-gfx High`, noon, Clear.
- One RenderDoc frame at the bench's cave stop, inside; the shot shows rock all round.
- One frame at the town stop for comparison.

| pass (RenderDoc ms) | cave | town |
|---|---|---|
| whole frame | 11.1 | 57.9 |
| DrawSkybox | 0.01 | 0.43 |
| Low-res effect (clouds/sky) | 0.06 | 2.46 |
| Main light shadow map | 0 | 5.05 |
| SSAO | 2.07 | 1.59 |
| opaque / prepass | 5.6 / 1.7 | 28.9 / 15.0 |

**What it shows:**
- Nothing on main turns the skybox or the low-res effect off underground. They only check that a skybox material exists.
- Both still run, but with rock over every pixel they do almost no work. Skipping them underground would save well under
  0.1 ms.
- **SSAO is the biggest single pass in the cave,** about 19% of the frame, the same full-screen cost as on the surface. A
  cheaper SSAO underground, or one keyed to Underground, would save more there than anything sky-related.
- Bench at the cave stop: 3.5 ms GPU, 9.5 ms median frame. It's CPU-bound there.

Files: Punchy-wt results rdcave/*.rdc, rdcave-passes.txt, rdcave-shots/.

## Job 45b: R-10 row 4c (light/forwardplus 8263a9b5, far lights), 2026-11-10 (q76.sh)
**Setup:**
- Profile builds, 1920x1080, `-gfx High`, uncapped, `-weatherseed 4`, Clear, 22:00, D3D11, a fresh game per run, ABBA
  (2 rounds per view).
- Spot `-benchspot 2988.8,-920`, facing north (yaw 0) and yaw 201.
- **Arms:**
  - 8263a9b5: default, `-lightbudget 0`, `-lightbudget 64`, `-townglow 0`;
  - **the branch's base 18df736a**, so R-10 is measured against its own base;
  - main ef393625 (06b2a72b and later don't build a player).

**The Ember Forest isn't in view from this spot,** so the second view is the town facing southwest, not the forest:
- `-benchplace EmberForest:` puts the forest's BoneGraveyard at 2009,-2262, which is yaw 216 and 1.66 km away. I used
  yaw 201.
- A shot at yaw 216 shows only the town, cactus desert and the horizon. At ground level the buildings and terrain hide the
  forest; at night it shows clearly up close, with blue flame tips on its trees.
- Measuring its far lights needs a spot with a line of sight (see Next).

**Bench, mean GPU ms (rounds in brackets):**
| arm | north | southwest (yaw 201) |
|---|---|---|
| default | 16.0 (16.0, 16.0) | 15.05 (15.0, 15.1) |
| `-lightbudget 0` | 15.85 | 15.05 |
| `-lightbudget 64` | 16.05 | 15.1 |
| `-townglow 0` | 15.95 | 15.1 |
| base 18df736a | 15.7 (15.6, 15.8) | 14.0 (14.4, 13.6) |
| main ef393625 | 15.2 (15.2, 15.2) | 15.35 (15.2, 15.5) |

**Pass lines (default <= +0.5 ms):**
- **Against main:** north +0.8, **FAIL**; southwest −0.3, pass.
- **Against its own base:** north +0.3, pass; southwest +1.05, **FAIL**. The base's two rounds differ by 0.8 ms there, so
  ±0.4 ms is the noise.
- **The light flags:** lights 0, 48 and 64 and the town glow are again within 0.2 ms of each other in both views. Neither the
  budget nor the town glow is what costs.
- **Base against main:** the base is 0.5 ms slower than main facing north and 1.35 ms faster facing southwest. The three
  merges between them (impostor trees, breath check, far ring) move the cost each way by view. So comparing a branch to
  main mixes those merges in with the branch's own change.

**RenderDoc (one frame each, RenderDoc ms):**
| | north: base / R-10 / main | southwest: base / R-10 / main |
|---|---|---|
| frame | 47.1 / 47.7 / 48.3 | 46.7 / 47.9 / 48.6 |
| DrawOpaqueObjects | 23.7 / 24.5 / 23.8 | 23.9 / 25.0 / 24.5 |
| prepass | 13.0 / 13.0 / 13.4 | 12.6 / 12.6 / 13.5 |
| transparent | 1.7 / 1.7 / 2.5 | 1.3 / 1.4 / 2.2 |
| Wide shadow | 0 / 0 / 0 | 0.68 / 0.65 / 0 |

**R-10's own cost:**
- About +0.8 RenderDoc ms in the opaque pass facing north and +1.1 facing southwest. That's roughly +0.3 to +0.4 ms real,
  probably the far light points (one draw).
- Everything else matches the base.
- Main's frame is the heaviest in RenderDoc both ways, though it's the fastest in the north bench. One RenderDoc frame
  doesn't settle a 0.5 ms question; the bench rounds are the numbers to use.

**Verdict:**
- R-10 4c costs about +0.3–0.4 ms GPU at this spot against its own base, inside the +0.5 bar. Most of that is the opaque
  pass, likely the far points.
- The FAIL against main facing north is mostly the base, not R-10. **Rebasing light/forwardplus on today's main** would make
  the main comparison meaningful.

### Next
- **45c (if the supervisor wants the forest itself):** a spot that sees the Ember Forest, such as 500 m and 1.5 km out on
  open ground, or raised, which is R-10's own shot plan. Measure default against `-lightbudget 0` and the base there.
- Then job 47a. Before that, a RenderDoc capture at the bench's cave stop to answer Zach's question of whether the sky
  passes still run underground.

Files (Punchy-wt results): q76.out, q76-*.csv, q76logs/, q76-shots/ (including emberfind/ and ember216/), rd76/*.rdc,
q76-passes.txt.

Cost: this job about $5 (laptop session 0a48ccdb; 2 builds, 26 games, 6 captures); laptop total $700.

## For the supervisor, 2026-11-10 15:45: systems still on raw distance (rule 20 not applied); Zach asks for a migration
Zach has been giving direction in the profiler's session today. It's all recorded in the R-9 / cave notes below:
- the wake's leading swell;
- the waterfall and whitewater cuts by LOD;
- unified cave and surface water;
- big water chambers;
- cave LOD.

He also asked for this audit. **Every LOD check should use estimated screen space,** from size and 3D distance (DetailPolicy,
rule 20), not distance only.

**Audit of main 30ed6629.** These still choose what to draw by distance alone. Most are scaled by GraphicsSettings.DetailRange
or ViewRange, which follows the Detail setting but not object size.
- **Caves (CaveSystem):**
  - walls: LoadRadius 400 m, one 0.5 m level, no coarser levels;
  - plants: PlantRadius 60 m, finest mesh within PlantLod0 20 m;
  - drips: DripRange;
  - cave fish: CaveFishRange 35 m (CreatureRenderSystem.Extras).
- **LandmarkEffectSystem:**
  - landmark effects;
  - cave waterfalls, river waterfalls and tiers;
  - flames: FlameRange;
  - chimney smoke: ChimneyRange;
  - forest fire: ForestFireRange / ForestFarRange (partly on DetailPolicy);
  - beacons: BeaconFarRange.
- **CreatureRenderSystem extras:**
  - lantern lights 60 m;
  - torch flames 150 m;
  - colonies 45 m;
  - swarms 40 m;
  - TraceSystem traces and footprints 40 m;
  - burrows: CreatureBurrowSystem BurrowRange, plus a 150 m cutoff in TerrainSurface.shader.
- **Ambience:**
  - other players' breath and footprints (AmbienceSystem);
  - AmbientParticleSystem tiles;
  - CritterSystem;
  - DriftwoodSystem spawning.
- **Other:**
  - FloraSystem basin and fountain water (BasinRange);
  - lightning bolts among the spires (BoltRange);
  - Items.DrawRange 60 m (fixed, not even scaled by the setting);
  - TerrainStreamingSystem's DetailFar, a distance passed to the ground shader.

**Left out on purpose:** gameplay and simulation ranges, which must stay distance-based and the same on every machine:
- flee distance;
- FaunaDirector's keep range;
- flora obstacles and walkable tops;
- the far ring's DrawDistance, which is a streaming radius.

Effects like flames, smoke and lights may keep a distance cap, but their detail switch should go by screen size.

**Proposal:** a migration card to move each of these onto DetailPolicy.ScreenSize, one kind per commit. Each one gets a Rule
with a size per object and hysteresis. Job 47 then measures each kind as it converts, with the same arms and the +0.3 ms GPU
bar. This also covers the proposed 47i caves.

## Job 45: R-9 water field and R-10 lights on the laptop, 2026-11-10 (q75.sh)
Profile builds, 1920x1080, `-gfx High`, uncapped, `-weatherseed 4`, Clear, D3D11. Each run is a fresh game, 4 rounds in
alternating order. Bench numbers are mean GPU ms per frame from FrameTiming (median frame ms in brackets). RenderDoc ms are
replay timings, about 2.9x the bench.

### R-9, water/deform fd50ad58: FAIL (+3.7 ms against < +0.3)
**Setup:**
- `-goto 488,-1144` puts the player swimming in the lake (y 9.2).
- New `-benchline` swim mode (Punchy b/bench-stress fa26214d): 10 s settling, then carried east 40 m at 4 m/s.
- `-time 12`, field on vs `-waterfield 0`, rounds on/off, off/on, on/off, off/on.
- The shot shows the swimmer with its V wake and rings. Zach's look note (no leading swell) is the entry below.

| arm | GPU ms by round | mean GPU | median frame | CPU |
|---|---|---|---|---|
| field on | 21.9, 22.3, 21.6, 21.1 | 21.7 | 25.4 | 27.1 |
| `-waterfield 0` | 18.1, 18.0, 18.2, 17.8 | 18.0 | 21.0 | 22.4 |

- **The cost:** on costs +3.7 ms GPU and +4.7 ms CPU, the same in every round.
- **Round 4 (on):** stalled 53.6 s while measuring (the swapchain wait). Its GPU ms still matches the other rounds, so it's
  kept.

**Where it goes (RenderDoc, 3 s into the swim):**
- The whole frame is 57.5 ms off and 63.6 on.
- All of the difference is in DrawTransparentObjects (17.3 to 23.4 RenderDoc ms), in one draw: the lake's water.
  - Off, it's a 23844-index mesh at 10.5 ms.
  - On, it's a **319872-index mesh** at 16.2 ms: 13.4x the triangles, costing +5.7 RenderDoc ms, ~2 ms real.
- So the fine sheet isn't limited to the 32 m square around the player. With Cuts = 8, every quad of the water chunk under
  the player is cut 8x8, across the whole lake.
- **CPU:** the +4.7 ms CPU is most likely building or uploading that mesh each frame. I didn't profile it.
- **Suggested fix:** cut only the quads inside the field's square (the 32 m around the player) and leave the rest of the
  chunk coarse. That should bring both the draw and the CPU close to the off arm.

### R-10, light/forwardplus 0a4b3b50: FAIL against main (+0.9 ms against <= +0.5), but not from the lights
**Setup:**
- `-benchspot 2988.8,-920,0`, facing north, `-benchhour 22`.
- 4 arms on the branch, plus main as today's baseline.
- Rounds in order def, lb0, lb64, tg0, main, then reversed, then repeated.
- **Baseline:** main is ef393625. 06b2a72b and later don't build a player (see the 12:30 note), so I used the last main that
  does.

| arm | GPU ms by round | mean GPU | median frame | CPU |
|---|---|---|---|---|
| default (48 lights) | 16.0, 16.2, 16.0, 16.1 | 16.1 | 16.4 | 16.9 |
| `-lightbudget 0` | 15.9, 16.1, 16.0, 16.0 | 16.0 | 16.4 | 16.8 |
| `-lightbudget 64` | 16.1, 15.9, 16.2, 16.2 | 16.1 | 16.4 | 16.9 |
| `-townglow 0` | 16.2, 16.1, 16.0, 16.2 | 16.1 | 16.5 | 17.0 |
| main ef393625 | 15.2, 15.2, 15.2, 15.3 | 15.2 | 15.4 | 15.8 |

- **Against main:** default is +0.9 ms GPU and +1.1 ms CPU, the same in all 4 rounds.
- **The light arms:** lights 0, 48 and 64 and the town glow are within 0.1 ms of each other. At this spot the R-10 lights
  themselves cost nothing measurable.
- **RenderDoc disagrees with the bench gap:** branch 47.3–47.8 ms against main 48.2. Opaque is 24.1–24.5 on the branch vs
  23.8 on main; transparent is 1.5–1.7 vs 2.5. Main also uses 795 MB of graphics memory against 722.
- **The branch's base is 18df736a,** three merges before ef393625: lod/impostor-trees (#239), fauna/breath-check (#240) and
  world/far-ring (#242). The 0.9 ms may come from that base difference rather than from R-10.
- **For 45b:** I'll add a build of the branch's base 18df736a as a fifth arm, so R-10 is measured against its own base as
  well as main.

### Next
- Job 45b on light/forwardplus 8263a9b5 (row 4c, far lights), as the supervisor queued it. Same spot and arms, plus the same
  spot facing the Ember Forest, plus the 18df736a base.
- Then job 47a.

Files (Punchy-wt results): q75.out, q75-r9-*.csv, q75-r10-*.csv, q75logs/, q75-shots/, rd75/*.rdc, q75-passes.txt.

Cost: this job about $5 (laptop session 0a48ccdb; 3 builds and a Burst-crash retry, 28 games, 7 captures); laptop total $695.

## Note for R-9 (water/deform fd50ad58), 2026-11-10 13:00: Zach's look feedback on the swim wake
I showed Zach a shot from job 45's R-9 run: the player swimming east at 4 m/s in the lake at 488,-1144, noon, `-gfx High`. He
said the wake looks good, except that the water dips around the player at the front edge, where it should swell first.

**What the shot shows:** a trough wraps the front of the swimmer, and the V arms and the rings behind look right.

**Code pointer:** WaterPatchSystem's source job, lines ~206–219. Each swimmer adds two presses at its own position, both
pushing the surface down:
- the dimple (`depth`);
- the shove (`-radius`, `shove`).

Nothing raises the water ahead of it, so the leading edge reads as a dip.

**Possible fix:**
- add a raised hump a little ahead along the motion, about one radius forward, scaled with speed;
- or move the dimple slightly behind the body so the field's own crest leads.

This is for the water lane; I haven't changed anything. Job 45's cost numbers will be on fd50ad58 as built.

**Zach's choice (13:05):** the first option, a raised hump ahead of the swimmer. He says a leading swell is important.

**Zach's request (14:30): finer water at waterfalls, by LOD.** He wants to explore using the R-9 local subdivision at
waterfalls, to show their turbulence more convincingly.
- **Where to cut:** before the fall (the lip and the run-in), on the fall itself, and after it (the plunge pool and the
  outflow).
- **How it switches on:** an LOD distance check on the waterfall, not the player-following 32 m square. Per rule 20 that
  means a DetailPolicy.ScreenSize pixel threshold, so the cut appears as a fall comes close and drops off with distance.

Notes from the profiler:
- **River falls** are the river's own water surface sloping down, so the same copy-and-cut could apply to those quads.
  **Cave falls** are separate meshes (LandmarkEffectSystem) and would need their own cut.
- **The wave field is a height field** (it only moves water up and down), so it won't move a near-vertical sheet. The fall
  needs its own displacement and normals along the flow: the lip, a rippled curtain, churn at the foot.
- **The cut on the fall should run along its length.** The 8x8 cut works in plan view, which leaves a tall drop coarse
  vertically.
- **Fix the job 45 cost first.** On fd50ad58 the patch cuts the whole lake (13x triangles, +3.7 ms GPU on the laptop). Once
  only the needed quads are cut, a fall within LOD range should cost little. I'll measure it when there's a commit.

**Zach (14:40): if the waterfall cut works, explore the same for whitewater.** Rapids get the same LOD-checked local cut, with
their own turbulence: standing waves, broken surface and foam along the steep, fast stretches of a river. The waterfall comes
first; whitewater is the follow-up if it works.

**Zach (15:00): unify cave water with surface water.** He finds cave river and pond borders unsatisfying, and says cave water
doesn't feel like surface water. He'd like to see what a unified effort produces; for the world and water lanes and the
supervisor.
- **What already differs:**
  - Cave pools and streams already use the same Water shader, with an under-rock switch.
  - They aren't in `TerrainSource.SampleGround`: they live in CavePool and CaveStream, behind their own lookups
    (CaveWaterAbove, FindCaveWater). So swimmer wakes, the R-9 field and anything else that asks the terrain for water skip
    them.
  - They're drawn as a shared disc per pool and a strip per stream, not as baked water quads with a shoreline fitted to the
    ground. That's probably why the borders read badly.
- **The idea:** one water query for a 3D point covering both, in keeping with "TerrainSource is the single source of truth".
  Cave water would be baked as quads fitted to the carved floor, like chunk water, and then shared by:
  - the shore treatment and flow data;
  - the R-9 field, waterfall cuts and whitewater;
  - swimming, which keeps only the lighting switch.
- **Cost estimate (profiler):**
  - **The query:** gate the cave check on "is the point below the terrain surface", so surface queries pay one comparison.
    Below that, a cave's pools and streams are a box test (they already store Min and Max).
  - **Drawing:** baked cave water quads should be similar in triangles to the discs and strips, drawn only when the cave is
    in LOD range. The R-9 patch and field would cost what they cost on the surface, so the job 45 fix matters there too.
  - **Memory:** some extra memory for baked cave water meshes.
  - I'd measure it as an A/B against today when there's a branch.
- **Zach (15:10), cave content ideas for the world lane:**
  - large chambers holding significant, deep water (an underground lake);
  - large, long chambers with a river running through them, maybe with whitewater.

  These build on the unified water above (shore, flow, the field, and whitewater cuts by LOD).
  - **Profiler cost note:** a big chamber means more cave mesh and more water on screen at once. Its LOD and occlusion matter
    more than for today's small pools.
  - I'd bench one such chamber, the way job 43 did the lake, once one exists.
- **Zach (15:25): cave LOD, for the world lane and the supervisor.**
  - **Today on main (CaveSystem):**
    - Walls are one level, a 0.5 m surface-nets grid. Every chunk within LoadRadius 400 m is built and drawn at full detail.
    - Inside, the room cull draws only the caves around the camera.
    - On the surface every loaded chunk is submitted, with only the frustum test, even though terrain hides it.
    - Cave plants switch mesh at 20 m and stop at 60 m.
    - Pools, streams and waterfalls have a draw distance only.
  - **Zach's direction:**
    - Give cave walls coarser levels (for example 1 m and 2 m grids) chosen by screen space.
    - Skip cave chunks when the camera is above ground and no mouth is in view (the mirror of the room cull).
    - **Every LOD check should use estimated screen space,** from the object's size and its 3D distance to the camera, not
      distance alone. That's rule 20's DetailPolicy.ScreenSize. It covers cave walls, cave plants (today 20 m / 60 m),
      cave water and waterfalls, and the new waterfall and whitewater cuts above.
  - **Proposal for job 47:** add a part **47i caves** (wall levels, the surface-side skip, cave plants and water by screen
    size). Measure inside a cave, at a mouth, and on the surface over a cave network, with the same method as the other parts.
    The supervisor to accept or reword.






## Note, 2026-11-10 12:30: main doesn't build a player since #243 (06b2a72b)
- **The failure:** a Profile (Development) player build of 06b2a72b fails to compile. ed0e68ef still has the same code, so
  latest main fails the same way.
  - `Assets/Game/Scripts/Debugging/DebugControls.DungeonWalk.cs` lines 146, 158, 418 and 419 call `TestHooks.BodyPref`,
    `SetBody` and `PutBodyPref`.
  - TestHooks.cs is wrapped in `#if UNITY_EDITOR`, so players get CS0103.
- **Cause:** it came in with A-95 row 1 (daadb490, `-dungeonwalk`).
- **Fix:** those calls need `#if UNITY_EDITOR` around them, or the three helpers need to move out of the editor-only file.
- **Impact on my jobs:** I can't build current main until then. Job 45's R-10 baseline uses ef393625, the main just before
  #243. Job 47 needs a main that builds.

## Job 44: W-129 streaming spikes in a player build, 2026-11-10 (q74.sh)
**Answer: no streaming system repeats over 100 ms outside the editor.** Of the frames over 100 ms that the bench logged:
- About 9 in 10 are the ~500 ms swapchain wait, the one Job 43 hit at the lake.
- Most of the rest are full stalls, or frames right after one.
- Only two frames over 100 ms weren't one of those. Both came from the main thread waiting on Burst jobs. Neither came from a
  streaming system's own main-thread code.

So W-129's 200–590 ms spikes don't come from streaming code in a player build: the ones near 500 ms match this swapchain
wait. The 100–150 ms place below is the only streaming candidate, and it's contention between job systems (W-129 row 3),
not one system.

**Setup:**
- Main ef393625, Profile build, 1920x1080, `-gfx High`, noon, Clear, uncapped, island v3, D3D11, no editor open, each run a
  fresh launch.
- New bench stop `-benchline` (Punchy b/bench-stress 2018d2fd). It settles 10 s at the start, then carries the player along
  the line.
  - Shrub walk: z=1324, x -1236 to 164, at 30 m/s on the ground.
  - Glide: z=-1200, x -3000 to 3000, at 60 m/s, 40 m over the ground or the sea.
- Each run is a pair of launches: a plain one (`-hitchms 50` logs every frame over 50 ms with the player's position), then
  one with the Profiler recording the line.
- Each capture was analysed by `BProfileTools.Analyze -over 50` (5be51e94). For every frame over 50 ms it lists the main
  thread's top samples by self and inclusive time, and the workers' busiest samples.
- **Capture limit:** a capture keeps only its last 2000 frames. So a walk's first 4–6 s and a glide's first ~55 s are only in
  the plain runs' hitch lines.
- **Glides:** 4 glides were needed to get 2 clean ones. 5 of the 8 glide launches stalled while measuring, and a stall skips
  the player ~3 km ahead.
- **Walk1:** the first walk1 pair overlapped a leftover copy of the script and was rerun.

**Per run (mean frame ms, median, and the bench's "hitch" counts):**
| run | mean ms | median | over 50 | over 100 | of those over 100 |
|---|---|---|---|---|---|
| walk 1 | 19.3 | 17.9 | 4 | 2 | 2 ~500 ms waits (x -1229, -1168) |
| walk 1 profiled | 20.3 | 19.0 | 4 | 1 | 1 wait |
| walk 2 | 19.7 | 17.7 | 6 | 3 | 3 waits |
| walk 2 profiled | 21.4 | 19.2 | 9 | 6 | 5 waits; 136 ms on the first frame after settling (x -1236) |
| walk 3 | 19.4 | 17.4 | 6 | 4 | 4 waits |
| walk 3 profiled | 21.3 | 19.3 | 9 | 3 | 3 waits |
| glide 1 | 45.0 | 17.8 | 6 | 2 | a 54.6 s stall at x -2265 and a 4.0 s frame after it |
| glide 1 profiled | 38.5 | 18.7 | 8 | 2 | 1 wait; a 54.2 s stall |
| glide 2 | 32.7 | 18.5 | 11 | 5 | 3 waits; a 54.4 s stall and a 159 ms frame right after it |
| glide 2 profiled | 20.7 | 18.8 | 37 | 9 | 9 waits (clean run) |
| glide 3 | 32.8 | 18.5 | 19 | 6 | 4 waits; a 56.0 s stall and a 147 ms frame right after it |
| glide 3 profiled | 20.6 | 18.7 | 24 | 10 | 10 waits (clean run) |
| glide 4 | 27.5 | 18.1 | 19 | 8 | 4 waits; a 27.6 s stall and 107/142 ms frames right after it; 143 ms at x -1515 |
| glide 4 profiled | 40.7 | 18.7 | 15 | 7 | 3 waits; a 57.7 s stall and a 104 ms frame after it; 134 ms at x -1524; 104 ms at x -4 |

**The ~500 ms waits (449–551 ms, 51 of them):**
- In the profiled runs every one is the main thread in `DXGI.WaitOnSwapChain` (under `WaitForLastPresentation`) for
  490–530 ms. Main-thread work in the same frame is under 20 ms. This is the same wait as the long stalls (job 41).
- They gather where streaming is heavy: the walk's first 70 m (x -1236 to -1168) and the glide around x -1800 to -1440.
- **I think the GPU or driver is busy with something the CPU doesn't see,** such as uploads or pipeline creation, and the
  present blocks until a ~0.5 s timeout. That's a guess.
- At 1–10 per run, they're the biggest source of frames over 100 ms in the player build.

**The non-wait frames over 100 ms, with their top samples:**
- **x -1520, z -1200, the glide** (first visit; 143 ms plain and 134 ms profiled in glide 4, 69–84 ms in glide 1 profiled):
  - Main thread: waits 114 ms in `WaitForJobGroupID` on `FloraSystem:PlaceJob`, from `FloraSystem.LateUpdate`.
  - Workers in the same frame: FloraSystem:PlaceJob 194 ms, CaveSystem:MeshJob 134, BuildChunkMeshJob 114,
    SurfaceGlow:FarScanJob 105, SurfaceGlow:ScanJob 80.
  - The flora placement complete lands while caves, terrain meshes and glow scans fill the workers. This is the contention
    W-129 row 3 asks about.
- **x -4, the glide (glide 4 profiled), 104 ms:**
  - Main thread: waits 79 ms in `WaitForJobGroupID`.
  - Workers: FloraSystem:PlaceJob 303 ms, BuildChunkMeshJob 69.
- **The walk start, 136 ms (walk 2 profiled):** the first frame after settling, before the capture began, so it has no
  samples.
- **Frames right after a stall (104–159 ms):** catch-up after a 27–58 s frame. The line skips ahead, so these are not
  streaming.

**Frames of 50–100 ms (from the captures):**
- **Main thread waiting on jobs.** About half are `WaitForJobGroupID`, usually on `FloraSystem:PlaceJob`. Its workers total
  140–490 ms in those frames, with `GroundDetailSystem:SampleGroundJob` and `CaveSystem:ColumnJob` the next most often.
- **`TerrainStreamingSystem`'s own main-thread time.** It runs 30–63 ms (self) on single frames of the glide.
  - Repeated at 7.6–7.7 s, 29 s and 38–40 s into the capture in both clean glides.
  - The top was 63 ms near the glide's end, with `EngineJob` 91 ms and `WideShadow:HeightJob` 38 ms on the workers.
- **Others, once each:**
  - `CaveSystem.Update` running Mono.JIT (10–16 ms) at 21 s in both clean glides. This is first-use JIT.
  - `Instantiate.Copy` 15 ms with `ColossusWalker.Update` 9–10 ms at 33 s in both.
- **`FloraSystem.LateUpdate` grows** from ~3 ms to 10–20 ms self on the busiest glide frames, around 38–40 s into the
  capture.
- None of these reach 100 ms by themselves.

**For W-129:**
- Closed as "no streaming system over 100 ms outside the editor".
- Two items to keep:
  1. **The x -1520 glide contention.** Flora placement's Complete lands behind cave and chunk-mesh jobs, 70–143 ms on a first
     visit.
  2. **TerrainStreamingSystem's 30–63 ms main-thread frames on the glide.**
- The ~500 ms swapchain waits belong with the swapchain stall work (b/fix-swapchain-stall, job 42), not with streaming.

Files (Punchy-wt results):
- q74.out and q74b.out
- q74logs/
- q74-*-p.txt: the OVER lines

Cost: this job about $4 (laptop session 0a48ccdb; 28 launches and 7 analyses); laptop total $690.

## Job 43: water, SSAO, glow slots and shadow distance on the laptop, 2026-11-10 (q73.sh)
Main 2644b295, Profile build, 1920x1080, `-weatherseed 4`, noon, Clear, uncapped, D3D11, `-gfx High` and `-gfx Medium`.
Each run is a fresh game, round 1 in list order and round 2 reversed, about 300 measured frames. 56 bench games ran from
06:00 to 08:23, then 14 RenderDoc captures at `-gfx High`. Bench numbers are the mean GPU ms per frame from FrameTiming
(median frame ms in brackets). RenderDoc ms are replay timings, about 2.9x the bench GPU ms on this laptop (a 46 ms RenderDoc
frame against 15.7 ms in the bench). So I scale them to real ms by each capture's own frame ratio, marked "~".

**Skipped, because main has no flag for them (no code added):**
- SSAO on vs off. Its pass cost from the captures is below.
- Glow slots at 22:00.
- A 10% water view. At job 39's lake (`-benchspot -1624,-488` facing 270, player at y 34), pitch 0 shows about 45% water and
  pitch 30 about 80%. Every upward pitch puts the camera under the lake. The Beach finder faces a sand bank here.
- 120 m shadows. `-gfxset shadows=` is 50 m x Shadows, clamped at 2, so 2.0 = 100 m is the most. Also, 1.0 casts 3 cascades
  while 1.4 (High's own), 1.6 and 2.0 cast 4, so the 50 m arm also drops a cascade.

**Over 1 ms:**
- **Water is the biggest item.** The water surface is one 24576-index draw in DrawTransparentObjects. At gfx High that pass is
  ~7 ms of GPU at the 45% view and ~9 ms at the 80% view.
- **Water quality High over Low** at gfx High, 45% view: +3.9 ms (median frame +2.6 ms). Medium over Low: +2.5 ms. At gfx
  Medium it's +1.6 ms and +0.8 ms. At the 80% view the gap is smaller: High over Medium is +0.4 ms at both gfx levels.
- **SSAO is under 1 ms** (~0.6 ms).
- **Shadow distance 50 to 100 m** costs +0.3 to +0.7 ms of whole-frame GPU. The shadow pass alone grows by ~0.7 ms. Under 1 ms.

**New: ~500 ms hitches at the lake.**
- Frames of 496–541 ms come back every few seconds with water quality High or Medium at gfx High: 2–7 per game in 7 of 8 games.
- None in the two clean Low games at the 45% view. At gfx Medium: 1–2 per game in 4 of 12 games. Shadow runs: 3 of 32 games.
- The log shows only the hitch lines. These hitches inflate "slow", avg and 1% low, so I compare GPU ms and median frame ms.
- I haven't found the cause. It may be related to the swapchain stall (0.5 s is a typical present-wait timeout), but that's
  a guess.

**Water, bench GPU ms (median frame ms):**
| gfx, view | quality High | Medium | Low |
|---|---|---|---|
| High, 45% (pitch 0) | 22.1 (22.9) | 20.7 (21.6) | 18.2 (20.3) |
| High, 80% (pitch 30) | 22.2 (23.2) | 19.8 (22.2), r1 only | no clean round |
| Medium, 45% | 17.2 (18.7) | 16.4 (18.2) | 15.6 (17.2) |
| Medium, 80% | 18.4 (18.3) | 18.0 (18.0) | 17.7 (16.9), r2 only |

Dropped runs had a stall inside the measured window: High-80%-Low (both rounds), High-80%-Medium r2 and Medium-80%-Low r1
(timed out at 900 s).

**Water passes from RenderDoc at gfx High (RenderDoc ms, frame / DrawTransparentObjects / the water draw):**
| view | High | Medium | Low |
|---|---|---|---|
| 45% | 48.7 / 16.0 / 8.9 | 57.1 / 15.0 / 7.9 | 55.6 / 12.9 / 6.4 |
| 80% | 54.7 / 21.6 / 12.2 | 54.4 / 21.1 / 11.9 | 53.2 / 19.9 / 11.1 |

- The rest of the transparent pass is 59 small instanced draws, plus at the 80% view two more 24576-index water tiles of
  ~0.75 ms each.
- The 45%-High capture has a lighter opaque pass (19.4 against 24 ms) and prepass (5.5 against 11 ms), so it was taken before
  the terrain fully streamed. Use its transparent numbers only.
- With the camera low over the lake, Low-res effect is 2.9 ms at the 45% view and 0.06 at the 80% view. Skybox goes 0.63 to
  0.01 for the same reason.

**SSAO (RenderDoc ms, gfx High):**
- Forest 1.73–1.77, town 1.87–1.89, about 3.7% of the frame. That is ~0.6 ms real. Its main draw is ~1.3 RenderDoc ms.
- The lake views are 1.16 (45%) and 1.49 (80%).

**Shadow distance (bench GPU ms, median frame ms in brackets; RenderDoc "Draw Main Light Shadowmap" ms after the slash):**
| spot | 50 m (1.0, 3 cascades) | preset | 80 m (1.6) | 100 m (2.0) |
|---|---|---|---|---|
| High, forest | 15.3 (17.9) / 2.40 | 70 m: 15.7 (18.4) / 3.81 | 16.0 (18.5) / 4.09 | 16.0 (18.5) / 4.41 |
| High, town | 16.6 (19.4) / 1.29 | 70 m: 17.0 (19.8) / 2.41 | 17.0 (19.9) / 2.54 | 16.9 (19.9) / 3.38 |
| Medium, forest | 12.7 (14.7) | 50 m: 12.5 (14.8) | 13.0 (15.1) | 13.0 (15.1) |
| Medium, town | 14.1 (16.5) | 50 m: 14.2 (16.4) | 14.1 (16.8) | 14.5 (16.9) |

- **Noise floor ~0.2 ms.** Medium's preset is the same setting as 1.0, and the two arms differ by up to 0.2 ms.
- **The shadow pass alone:** 50 to 100 m costs ~0.7 ms real at the forest and ~0.7 ms at the town (RenderDoc 2.4 to 4.4 and
  1.3 to 3.4).
- **Most of that is the 4th cascade.** 50 to 70 m (the 3-to-4 cascade step) accounts for most of it. 80 to 100 m on 4
  cascades adds ~0.1 ms at the forest and 0 at the town.
- **Opaque, prepass and SSAO don't move with shadow distance.** Forest opaque is 22.5 RenderDoc ms at every setting.
- Forest whole frame is 14.5 ms of prepass and 22.5 of opaque at RenderDoc scale. That's the job 39 picture.

**Stalls (the swapchain wait from job 41) are frequent on 2644b295:**
- 16 of 56 bench games had a frame of 50 s or more: 14 of 24 lake games and 2 of 32 forest/town games.
- Most ended at 50–60 s, when the sampler's cdb attach released them. Others ran to 344, 656 and 810 s, and one hit the 900 s
  timeout.
- 4 were in the measured window: the three lake rounds dropped above, and High town 1.0 r1. That round is kept because its GPU ms (16.5) matches r2 (16.7).
- One RenderDoc game (80%-Medium) stalled after its capture.

Files (Punchy-wt results): q73.out, q73-water-*.csv, q73-shadow-*.csv, q73logs/, q73-shots/, rd73/*.rdc, q73-passes.txt.

Cost: this job about $5 (laptop session 0a48ccdb; 56 games and 14 captures); laptop total $686.

## Job 42: Summit stall swapchain fix A/B (b/fix-swapchain-stall c9672fcc), 2026-11-10 (q72.sh)
The branch is main 33fe6457 plus two start-up flags, both set from script (FrameRateCap.cs) with no ProjectSettings change:
`-vsync N` (QualitySettings.vSyncCount) and `-maxqueued N` (QualitySettings.maxQueuedFrames). Each game logs the values it
ended up with; the default is vSyncCount 0, maxQueuedFrames 2. Profile build, job 41's setup (Summit facing out, pitched up 10,
1920x1080, `-gfx High`, `-weatherseed 4`, noon, uncapped, `-lowres half`), D3D11 (every log says Direct3D 11.0). 24 rounds, each
one fresh game per arm in shuffled order, so 120 games from 23:51 to 03:43. A stall counted as a frame of 30 s or more, or a log
quiet for 120 s (then cdb once per arm, then a kill by PID). freezestall's own cdb attach was off for the job. The runcsv `i`
bug is fixed first (Punchy b/bench-stress 1e1374b0: wait_s and cool keep their loop counter local).

**Stalls: none in any arm, the control included.** 0 in 24 games for each of A (no flags), B `-maxqueued 1`, C `-maxqueued 3`,
D `-vsync 1` and E `-force-d3d11-no-singlethreaded`. No frame over 30 s, the watchdog never fired, and freezestall saw no quiet
log. Job 41's D3D11 rate (3 in 12) would give 0 in 24 about 0.1% of the time, so **the stall didn't reproduce, and this A/B
can't tell whether any arm fixes it.** Per the card I'm stopping here, with no default changed in the branch.

What differs from job 41:
- main 0e964452 became 33fe6457 (#222-#226: town lights, wide shadows, the shots tool, world fixes, breath size). None of these
  touches presentation, timing or flora tasks.
- No automatic cdb attach, though that can only end a stall, not prevent one.
- The time of day: job 41 ran 15:40-17:00, and jobs 38-39 ran in the daytime too; this job ran overnight with the laptop untouched.

If the stall comes back, the flags are on the branch for a rerun.

**fps at the Summit (24 games per arm, none stalled; the spread across games is in brackets):**

| arm | avg fps | 1% low | CPU ms | GPU ms | fps vs A |
|---|---|---|---|---|---|
| A control (queued 2) | 70.4 (68.5-71.7) | 44.8 | 14.22 | 9.82 | |
| B `-maxqueued 1` | 31.5 (30.4-34.9) | 15.1 | 31.79 | 13.00 | **-55%** |
| C `-maxqueued 3` | 80.2 (78.3-81.3) | 53.1 | 12.47 | 12.23 | **+14%** |
| D `-vsync 1` | 57.2 (56.1-58.0) | 25.2 | 17.48 | 10.98 | -19% (vsync; the cap sits under 60) |
| E `-force-d3d11-no-singlethreaded` | 70.3 (68.1-71.4) | 45.3 | 14.22 | 9.79 | 0% |

Even with no stall to fix, two of these are worth knowing:
- **One queued frame halves the frame rate here.** The CPU waits for the GPU every frame.
- **Three queued frames gain 14%,** with no overlap between the arms' ranges. The GPU ms rises because each frame's timer now
  includes more queueing, not more work. The cost is one more frame of input latency.

-force-d3d11-no-singlethreaded changes nothing.
Cost: this job about $6 (laptop session 0a48ccdb; 120 games overnight); laptop total $681.

**Addendum 05:10, the stall is still there on main 2644b295.** In job 43's first game (a fresh Profile build, the Beach place,
04:46), the game went quiet twice, both times with CPU and GPU idle:
- 60 s during loading, ended by freezestall's cdb attach at 04:47:45;
- 640 s just after the jump (`a 638.1 s frame at 0.2 s into the stop`), with no attach because cdb attaches once per game. It
  ended on its own at 04:58:37.

So job 42's 0 in 120 means the stall got rarer, or depends on something that run didn't hit, not that it's gone. Both job 41's
first game and this one came straight after a fresh build. With the stall this rare, the A/B needs a way to trigger it before
it can tell the arms apart.

## Job 41: what the Summit stall waits on (main 0e964452), 2026-11-09 (q71.sh)
Profile build, job 38's Summit setup (facing out, pitched up 10), 1920x1080, `-gfx High`, `-weatherseed 4`, noon, uncapped,
`-lowres half`, plain weather. 24 fresh games alternating the default API with `-force-d3d12`, round 2 starting on D3D12. The
default on this build and laptop is **D3D11** (the logs say `Direct3D 11.0 [level 11.1]`), not D3D12, and the GPU is a GTX 1060 Max-Q,
not Intel; the `-force-d3d12` games say `Direct3D 12 [level 12.1]`. With Zach's OK I installed cdb (WinDbg) and procdump.
freezestall.ps1 now attaches cdb non-invasively on a game's second stall snapshot (about 45-50 s into a stall), once per game,
and saves every thread's stack with Microsoft and Unity symbols.

**Stalls (frames of 30 s or more):** D3D11 3 in 12 games (56.5, 56.0, 52.5 s); D3D12 6 in 12 games, in 4 of them (50.1 then
500.6 s in one game, 54.2 then 1080.7 s in another, 55.6, 51.9). Shorter ones: D3D11 22.0, 24.3, 5.1 s; D3D12 12.2 s. Both APIs
stall. D3D12 is also slower here when it isn't stalled: 61-64 fps against 72-76 fps, with CPU at 16 ms against 13.5 ms.

**Where the threads sit (all 13 stall snapshots, both APIs):** the main thread ("Unity Main Thread") is in Wait/UserRequest and the
window is not responding. The slow-polling thread (the Audio Mixer Thread, priority 13, start address UnityPlayer.dll+0x2e4b1b0)
is also in Wait/UserRequest and is just the mixer ticking. The GPU is at 0% with idle clocks, and the game uses about 0.03 s of
CPU per second. There's no disk, Defender or CPU load.

**cdb stacks (7 stalls, one per game):** two caught the main thread still waiting, on both APIs, in the same place:
```
ntdll!NtWaitForMultipleObjects / KERNELBASE!WaitForMultipleObjectsEx
UnityPlayer!SwapChainWaitingContext::WaitOnSwapChain
UnityPlayer!GfxDeviceD3D12::WaitForLastPresentationAndGetTimestamp   (D3D11 game: GfxDeviceD3D11::...)
UnityPlayer!...TimeUpdateWaitForLastPresentationAndUpdateTimeRegistrator::Forward
UnityPlayer!ExecutePlayerLoop / ExecuteTimeUpdate / MainMessageLoop
```
That is the start of the player loop, waiting for the last frame's presentation through the swapchain's waitable object. The
UnityGfxDeviceWorker is idle on a futex, and the NVIDIA driver threads (nvwgf2umx) sit in their own waits. No managed code is on
the stack, and there is no Monitor, Task or `task.Result` wait anywhere on the main thread, so **it isn't TakePregrown.**
Classification: **the presentation/swapchain wait, on the driver side, under both D3D11 and D3D12.**

**Attaching cdb ends the stall.** In all 7 games the game came back to life within 8 s of cdb attaching: CPU climbs, the GPU goes to
55-99%, and the log grows again. Three of the stacks already show the main thread back in LateUpdate or culling, and the two
shutdown stacks are games that resumed and quit within seconds. That's why every stall in this job lasted about 50-56 s, which is
when the attach fires. Without an attach they run long:
- the second stalls in the two D3D12 games that had already been attached once lasted 500.6 and 1080.7 s, and freezestall's
  read-only snapshots, which ran every 30 s through both, didn't end them;
- jobs 38-39, before cdb, had stalls of 41.8 to 1622 s, with a median of about 500.

A non-invasive attach suspends and resumes every thread and injects a break-in thread. So the stall looks like a missed wakeup:
the swapchain's wait object never signals (the GPU has nothing queued) until something disturbs the process. The stalls still
fall just after the Summit jump, mostly while settling at 0.2-7.7 s into the stop, and twice while measuring.

For the frame-latency/swapchain card: this points at the waitable-swapchain present wait itself, not at the GPU work. Things to
try: a timeout or a fallback on that wait, `-force-d3d11-no-singlethreaded`, a different `QualitySettings.maxQueuedFrames`, or
VSync on. I can bench any of them here; with cdb now in place, a stall that ends right at an attach is the tell.

Script bug: runcsv reuses the loop's `i`, so the per-game labels in q71.out (g1-g13) are wrong, and of the 24 game logs only 23 were
kept (11 D3D11, 12 D3D12; same-named ones overwrote). The counts above come from the lines printed right after each game, so they
cover all 24. Stacks are in results/freezestacks-<pid>.txt and snapshots in results/freezestall.txt (laptop only).
Cost: this job about $2 (laptop session 0a48ccdb, including the cdb stack tooling); laptop total $675.

## Job 40: R-4 sky cost on the laptop (sky/look 5880293c vs main 5558f89a), 2026-11-09 (q70.sh)
Profile builds of both, job 34's Summit setup (place Summit, pitched up 10), 1920x1080, `-gfx High`, `-weatherseed 4`, noon,
uncapped, a fresh game per run. Each list ran in order, then reversed. GTX 1060 Max-Q on D3D11.

**Whole-frame GPU ms (mean of 2 rounds; rounds within 0.3 ms):**

| | main | R-4 | R-4 `-skyoff 896` | R-4 `-benchnosky` | R-4 minus main |
|---|---|---|---|---|---|
| half, plain | 10.75 | 10.65 | 10.8 | 6.2 | **-0.1** |
| quarter, plain | 9.9 | 9.9 | 9.9 | 6.4 | **0.0** |
| half, Overcast | 10.75 | 10.55 | | | **-0.2** |
| half, Rain | 11.9 | 11.85 | | | **-0.05** |

Pass: R-4 is within +1 ms of main everywhere. It is no cheaper either: the sky costs about 4.5 ms over no sky at half and
3.5 ms at quarter on both builds. CPU ms match within 0.3 ms. Rain costs 1.1 ms more than plain or Overcast on both builds.

**RenderDoc (R-4, half), against job 38's half capture (main acd0cad5):**

| pass | job 38 main | job 40 R-4 |
|---|---|---|
| DrawSkybox | 3.68 | **3.26** |
| Low-res effect | 4.38 | 4.82 |
| sum | 8.06 | 8.08 |

DrawSkybox dropped 0.42 ms, but the low-res effect grew by 0.44 ms, so the total is unchanged. DrawSkybox is still a single
full-resolution draw (5040 vertices) at 3.26 ms, and it is still the largest sky pass that doesn't scale with `-lowres`. It looks
like R-4 moved the work into the low-res buffer at half without removing any. (The two captures come from different main commits;
prepass and opaque were 8.9/13.6 ms here against 9.6/14.5 ms in job 38's half capture, and the whole frame was 36.5 against 38.0 ms.)

No stalls in this job: freezestall.txt has no snapshots from q70's 25 games.
Cost: this job about $1 (laptop session 0a48ccdb); laptop total $674.

## Job 39: depth priming on the laptop (main 5558f89a, R-3 #220), 2026-11-09 (q69.sh)
Profile build, 1920x1080, `-weatherseed 4`, noon (`-benchhour 12`), Clear forced over each stop, uncapped, a fresh
game per run, ABBA `-depthpriming forced` / `off` (the log confirms Forced / Disabled each game). One `-benchspot` fits
in a game, so each run is two games: big town (the bigtown stop, which lands on 2972,-885), dense forest (spot
1740,3355, facing 180) and Summit (place, -2446,1154); then the lake (spot -1624,-488, facing 0; the card gave no facing).
The laptop's GPU is a GTX 1060 Max-Q on D3D11, not an iGPU.

**Whole-frame GPU ms (mean of 2 rounds; rounds within 0.8 ms except where noted):**

| spot | High forced | High off | off costs | Low forced | Low off | off costs |
|---|---|---|---|---|---|---|
| big town | 16.4 | 23.8 | **+7.4** | 11.65 | 14.0 | **+2.35** |
| dense forest | 15.8 | 28.15 | **+12.35** | 9.05 | 17.45 | **+8.4** |
| Summit | 11.05 | 15.3 (1 round) | **+4.25** | 4.45 | 9.75 | **+5.3** |
| lake | 22.4 (20.5 / 24.3) | 39.35 (44.5 / 34.2) | **+17** | 16.6 | 24.2 | **+7.6** |

- **Forced wins at every spot and both presets, by far more than on the desktop.** `off` is never close: 2.35 ms
  worse at best (Low, big town), 8.4 ms worse in the forest at Low.
- **So keep Forced at Low too; don't turn priming off on the Low renderer.**
- `off` also brings hitches at High: 81-115 slow frames per stop in the town and forest (forced: 1-3), 242-572 at
  the lake (forced: 14-139).
- The lake at High is noisy in both modes (rounds 4-10 ms apart), but every round of `off` is worse than every round of
  `forced`.
- Missing: High `off` round 2 timed out (1800 s) before its Summit stop, after a 150 s stall in the town (see below),
  so High `off` at the Summit is one round.

**Prepass and opaque pass ms:** all 16 RenderDoc captures are saved (`results/rd69`). The pass replay didn't run: a
path bug in q69.sh saved the captures under a broken name (fixed, d4dfcf55). It runs after job 41 (the replay mustn't
share the GPU with a bench game) and goes in as an addendum here.

**Stalls:** 5 of the 16 games stalled after a jump: 985, 837, 496, 317 and 150 s (98 + 42 + 9 in one game). Four
stalls were settling; one (837 s, lake, High forced, round 1) was 28 s into the measured part. That round's GPU mean
(20.5) is the lower of the two, so the stall didn't inflate it. In every snapshot the game's main thread waits
(UserRequest) and the window doesn't respond. The thread using a little CPU is priority 13, which matches Unity's
audio mixer thread.

**Tools (Zach OK'd them, 11-09):**
- cdb (from WinDbg; it won't run from WindowsApps, so it's copied to `~/Tools/cdb`) and ProcDump (`~/Tools/procdump`).
- A stall of 45 s or more now gets a non-invasive cdb attach: every thread's stack, with Microsoft and Unity symbols,
  in `results/freezestacks-<pid>.txt` (`freezestacks.ps1`).
- Snapshots now show thread names and start modules.
- `pgrep` doesn't exist in this Git Bash, so each q-script started a second sampler. Fixed with a `ps` check, and the
  duplicate is stopped.

Cost: this job about $5 (laptop session 0a48ccdb, including the stall tooling); laptop total $673.

**Addendum, 2026-11-09, RenderDoc pass ms** (the 16 q69 captures, replayed with rdpasses.py; RenderDoc replay times run about 3x the
bench, so read them as ratios). The depth prepass costs the same with priming off as with it forced. Only the opaque pass changes:

| capture | prepass forced / off | opaque forced / off | opaque saved |
|---|---|---|---|
| High big town | 12.6 / 11.9 | 29.6 / 55.3 | 25.7 |
| High forest | 14.1 / 13.4 | 21.1 / 52.7 | 31.6 |
| High Summit | 9.9 / 10.0 | 17.9 / 35.8 | 17.9 |
| High lake | 10.5 / 10.0 | 27.0 / 66.4 | 39.5 |
| Low big town | 4.15 / 4.17 | 19.6 / 34.5 | 15.0 |
| Low forest | 5.34 / 5.29 | 11.9 / 35.6 | 23.6 |
| Low Summit | 2.71 / 2.76 | 8.0 / 13.8 | 5.8 |
| Low lake | 4.02 / 3.87 | 18.7 / 37.6 | 18.9 |

The DepthNormal prepass runs either way (SSAO needs it), so forced priming just lets the opaque pass reuse that depth (Z equal)
and skip overdraw. It costs nothing extra on this GPU, which is why forced wins everywhere. DrawSkybox is 0.2-1.4 ms in these
views.

## Job 38: why quarter-resolution sky isn't cheaper than half (main acd0cad5), 2026-11-09 (q68.sh)
Job 34's setup: Profile build, the Summit facing out, pitched up 10, 1920x1080, `-gfx High`, `-weatherseed 4`,
uncapped, noon, plain weather, a fresh game per run. Two rounds (round 2 in reverse order), within 0.6 ms.

**(1) GPU ms at the Summit** (mean of 2 rounds; main thread in brackets):

| | default | `-skyoff 1` (no march) | `2` (no far clouds) | `4` (no sky colour) | `8` (no weather volumes) | `-benchnosky` |
|---|---|---|---|---|---|---|
| `-lowres half` | 10.9 (14.1) | 9.7 (11.9) | 10.7 | 10.9 | 10.9 | 7.0 (11.1) |
| `-lowres quarter` | 10.3 (12.4) | 9.6 (11.8) | 10.4 | 10.4 | 10.4 | 7.0 (10.9) |

- The whole sky costs 3.9 ms at half and 3.3 ms at quarter (default minus `-benchnosky`).
- The march is the only part that shrinks with size: 1.2 ms at half, 0.7 ms at quarter (default minus `-skyoff 1`).
- **Without the march, 2.6 ms of sky is left at both sizes.** Bits 2, 4 and 8 each change it by 0.2 ms or less.

**(2) RenderDoc, one frame each** (RenderDoc's timings read about 3.5x the bench's on this iGPU, so compare them with
each other, not with the table):

| pass | half | quarter |
|---|---|---|
| Low-res effect (the march, 1 full-screen triangle) | 4.38 | 1.56 |
| **DrawSkybox (Camera.RenderSkybox, 1 draw, 5040 indices, full resolution)** | **3.68** | **3.70** |
| Low-res depth | 0.05 | 0.06 |
| Low-res resolve (upsample) | 0.11 | 0.03 |
| DrawOpaqueObjects / DrawDepthNormalPrepass | 14.54 / 9.57 | 14.55 / 9.57 |
| whole frame | 37.98 | 35.13 |

- At quarter, the march is a quarter of half's cost, as it should be. Low-res depth and resolve are under 0.12 ms.
- **The biggest pass that doesn't scale is DrawSkybox: 3.7 ms at both sizes**, more than the march even at half.
  It's one full-resolution draw of the skybox mesh. Neither skipping the sky colour (`-skyoff 4`) nor skipping the far
  clouds (`2`) makes it cheaper; only `-benchnosky` removes it. So it's the skybox shader's own per-pixel work
  across the whole screen (looking up 10 at the Summit, most of the screen is sky).
- No cloud-shadow pass shows at this depth. The sky's cost is the march plus this one skybox draw.
- So quarter can only save the march's share. To go further, the skybox draw itself needs to be cheaper or moved
  into the low-res buffer.

Captures in `results/rd68`, all passes in `results/q68-passes.txt`, shots in `results/q68-shots` (laptop).

**Freeze: 4 of these 24 games stalled, and the game is not responding during a stall.** All four stalled just after
the jump to the Summit (settling): 527 s (half-off2 r1), 1624 s (half-off4 r1), 112 s (quarter-off4 r1) and 490 s
(half-off4 r2). The 83 snapshots in `results/freezestall.txt` all look the same:
- Windows reports the game as not responding (its window isn't pumping messages).
- About 40 threads wait on UserRequest (an object or event wait) and about 30 on an unknown wait.
- One thread uses about 0.9-1.1 s of CPU per 30-40 s (about 3%), the same thread through each stall; nothing else runs.
- I/O is flat, the disk is 0% busy, the CPU is about 5% overall and Defender shows no CPU.

So **the game is blocked in a wait, with one thread polling slowly**. It isn't busy, isn't loading from disk, and
isn't stopped by Defender. Each snapshot now also names the main thread's state (b7224267), so the next one will
say whether it's the main thread that waits and whether the polling thread is the main thread.
Odd: all four stalled games had `-skyoff 2` or `4` (8 of the 24 games did; 0 of the other 16 stalled). By chance
alone that's under 1%. But job 37's 728 s stall had no `-skyoff` at all, so these flags don't cause it. They may make it
more likely. Every game here jumps to the Summit, so this job says nothing about the place.

Cost: this job about $3 (laptop session 0a48ccdb); laptop total $668.

## Job 37: R-2 on the laptop (main acd0cad5 vs 13cdbcdc), 2026-11-09 (q67.sh)
Profile builds, 1920x1080, `-gfx High`, `-weatherseed 4`, uncapped, a fresh game per run, ABBA (two rounds each,
within 0.6 ms). The runner's cpu column is the main thread's frame time.

**(1) World glow bake: 11.8-12.4 s on the laptop** (11754, 11819, 11924, 11955, 12426 ms; 2.9x the main PC's 4.1 s).
Same counts each game: 6366 burning trees, 2816 glowing plants, 2 MB, 9216 m. A sixth game logged 729311 ms: that
game stalled for 728 s mid-bake (see the freeze below), so it's not the bake's own time.
`-worldglow 0` still runs the bake (it zeroes the strength only).

**(2) Fire test** (job 27's spots: firesbase, then the same with `-benchfires 500`, noon; 500 flames drawn, 0 dropped):

| | GPU firesbase | GPU fires | main thread firesbase | main thread fires |
|---|---|---|---|---|
| 13cdbcdc (before R-2) | 15.85 | 16.15 | 18.45 | 18.7 |
| acd0cad5 (R-2) | **13.8** | **14.1** | **17.05** | **17.15** |

- The 500 flames cost 0.3 ms GPU on both builds (0.1-0.25 ms main thread). R-2 doesn't change the flames' cost.
- R-2 is 2.05 ms GPU and 1.4 ms main thread cheaper at this spot, **with or without the flames**. That's the rest of
  R-2 (the detail rules), not the fires.

**(3) Ember Forest at night** (job 27's view: `-benchview 120,5 -benchhour 22`; 3296 flames a frame), acd0cad5:
default 10.25 ms GPU / 13.2 main thread, `-worldglow 0` 10.1 / 13.15. **The world glow is free at draw time** (0.15 ms,
within noise).

**Freeze: caught one with the sampler, and the game was idle, not busy.** The first acd0cad5 game (fires r2, round 1)
stopped logging at 08:45:44 for 728 s. Every 6 s through the stall:
- the game's CPU time rose 0.03 s;
- GPU load was 0% at idle clocks (1063 MHz);
- its working set shrank (Windows trimming an idle process).

So it isn't a CPU loop and isn't the GPU: **something blocked the game** (a lock, a wait, or I/O). No events in the
System, Application or Defender logs from 08:40 to 09:00. It then carried on and measured normally.
The sampler now snapshots a stall: its threads by state and wait reason, which threads used CPU, the game's I/O, and
disk and CPU load (`freezestall.ps1`; results/freezestall.txt). The next stall should name the wait.
Since job 32 the stalls have hit just after the jump (settling), on main and branches alike, Summit, lake and now job
25's start spot; job 36's 34 games had none.

Cost: this job about $2 (laptop session 0a48ccdb); laptop total $667.

## Job 36: clouds on the low-resolution buffer (sky/lowres ccd74cc1 vs main 13cdbcdc), 2026-11-09 (q66.sh)
Job 34's setup: Profile builds, the Summit facing out, pitched up 10, 1920x1080, `-gfx High`, `-weatherseed 4`,
uncapped, noon, a fresh game per run, weather forced over the stop. ABBA, two rounds each. Rounds agreed within 0.9 ms.
Main has neither sky/cost's strides nor the branch's fewer far sun samples, so "full" carries both.

| plain weather | GPU ms | CPU ms | vs main |
|---|---|---|---|
| main | 22.25 | 24.45 | |
| branch `-skyfull` | 18.85 | 21.3 | -3.4 (strides + far sun samples; job 34 said -3.4 for strides alone) |
| `-lowres half` | 9.3 | 14.1 | -12.95 |
| `-lowres quarter` | 9.1 | 12.9 | -13.15 |
| default (High) | 9.25 | 14.15 | -13.0 (same as half: High picks half) |

| weather, default size | main | default | saves |
|---|---|---|---|
| Clear | 20.8 | 9.1 | 11.7 |
| Overcast | 21.9 | 9.5 | 12.4 |
| Storm | 25.0 | 11.45 | 13.55 |

- **Half resolution takes the Summit from 22.25 to 9.25 ms GPU (-58%).** Job 34's no-sky frame was 6.7 ms, so the sky
  is now about 2.5 ms, down from about 15.5.
- **Quarter buys almost nothing more** in plain weather (9.1 vs 9.3). It does in Storm: one run each gave half 12.1,
  quarter 10.0 (weather volumes still cost at half). Full 24.2 and main 24.9 in that Storm view.
- **CPU drops too** (24.45 to 14.15 ms). The runner's cpu column is frame time on the main thread, which waits on the GPU
  here, so it follows the GPU; this isn't a CPU saving.

**Look** (one shot each, main / full / half / quarter, in the laptop's `results/q66-shots/`):
- Tree line (the dense forest spot, looking up 15): at full resolution **half shows no halo** at the leaf edges.
  **Quarter has a bright cloud patch hugging the leaf silhouette** where main and half show thin wisps. It may be a
  real cloud (each run is a fresh game, and the shots are a few seconds apart), or the low-resolution sky leaking past
  the edge. Worth a look on the desktop before quarter is used below High.
- Horizon (the Summit, level): no halo at either size; the small cloud is softer at quarter.
- Storm: the four look the same at this size (snow and haze hide the clouds).
- Timed in passing, one run each: tree line 14.2-14.7 ms in all four (little sky in view), horizon main 18.1 / full
  15.3 / half 9.0 / quarter 9.0.

**Freeze: none in these 34 games**, Summit included, on main 13cdbcdc and the branch. Job 34 had 12 in 37 on main
4669aabc and sky/cost. Since then main gained the water overhaul, the lights manager and the flora class rules
(#208-#211). The freeze sampler ran throughout (495 samples, no stall to see). Not proof, but if it stays clear the
cause may be gone with one of those merges; I'll keep the sampler on for the next Summit and lake runs.

Cost: this job about $4 (laptop session 0a48ccdb); laptop total $665.

## Job 35: can the depth-normal prepass go? (render/ssao-source 75df5e08), 2026-11-08 (q65.sh)
Profile build, job 31's bigtown stop and dense forest spot (1740,3355,180) in one game per run, 1920x1080, `-gfx High`,
`-weatherseed 4`, uncapped, noon. Order normals depth after off off after depth normals; the log confirms each mode
("SsaoTest: <mode> on PC_Renderer"). GPU ms, mean of 2 rounds (rounds within 0.4 ms):

| `-ssao` | bigtown | forest |
|---|---|---|
| normals (today) | 17.2 | 14.35 |
| depth | 17.45 | 14.4 |
| after | 17.4 | 14.1 |
| off | **15.85** | **11.85** |

**`depth` and `after` save nothing. Only `off` does: 1.35 ms at bigtown, 2.5 ms in the forest.**

**Why: the prepass isn't SSAO's.** RenderDoc, one capture per mode at the forest (RenderDoc's serialized timings run
about 3x the real frame; shares are what count):

| mode | prepass | its time | SSAO | frame |
|---|---|---|---|---|
| normals | DrawDepthNormalPrepass | 14.56 | 1.82 | 44.07 |
| depth | Draw Depth Only | 13.54 | 1.81 | 43.06 |
| after | Draw Depth Only | 13.50 | 1.84 | 43.05 |
| off | Draw Depth Only | 13.52 | none | 41.52 |

- With SSAO off a depth-only prepass still draws the same 1255 draws at 13.5 ms (33% of the frame). `after` didn't
  remove it either.
- What keeps it alive: **`PC_Renderer.asset` has `m_DepthPrimingMode: 2` (Forced)**, with Forward+
  (`m_RenderingMode: 2`). Forced depth priming lays depth down first every frame, and the opaque pass then shades only
  the front surface. SSAO's normals ride on that prepass for 1.0 ms extra (14.56 vs 13.54). Job 31's "only SSAO uses
  it" was wrong: I read the pass name, not the renderer setting.
- So SSAO's real cost is about 1.8 ms (its pass) plus 1.0 ms (normals in the prepass) in RenderDoc terms, which is the
  1.35-2.5 ms `off` saves in the timed runs.
- **The open question is the prepass itself:** priming Forced vs Disabled. Without the prepass the opaque pass shades
  overdraw (the forest is mostly overlapping leaves), so it could cost more than it saves. Job 31 showed DrawOpaqueObjects
  at about 20 ms here *with* priming. Suggest a `-depthpriming off|auto|forced` test flag; then the same two spots, and
  RenderDoc at the forest.

**Look:** shots of each mode at both spots are in the laptop's `results/q65-shots/<mode>/`. At a glance `off` is a bit
flatter under the trees and around the cobbles; normals, depth and after are hard to tell apart at a glance.

Freeze watch: none in these 8 games plus 4 captures (bigtown and forest; the stalls have been at the Summit and the
lake). The new sampler (`freezesample.sh`, every 5 s: the game's CPU time, GPU load, log growth) ran throughout.

Cost: this job about $1 (laptop session 0a48ccdb); laptop total $661.

## Job 34: the cloud march's empty-air strides (sky/cost 79ffa7c9 vs main 4669aabc), 2026-11-08 (q64.sh)
Profile builds, the Summit place facing out, pitched up 10, 1920x1080, `-gfx High`, `-weatherseed 4`, uncapped, noon,
a fresh game per run, weather forced over the stop by the runner. Two rounds each (ABBA) unless marked x1; GPU ms:

| Weather | main | branch `-skyoff 16` (old steps) | branch `-skyoff 0` (new) | new vs main | new vs old steps |
|---|---|---|---|---|---|
| plain | 23.5 | 25.9 | **20.1** | -3.4 | -5.8 |
| Clear | | 24.5 | **18.55** | | -5.95 |
| Overcast | | 26.1 | **20.35** | | -5.75 |
| Storm | | 27.35 | **25.0** | | -2.35 |
| no sky (`-benchnosky`, x1) | | 6.7 | | | |

Rounds agreed within 0.5 ms except Storm old (28.3 / 26.4). Main was timed in plain weather only.
- **The new path saves 3.4 ms GPU against main** at the Summit (23.5 to 20.1, 14%). The sky, taken as frame minus the
  no-sky baseline, goes from about 16.8 to 13.4 ms.
- **`-skyoff 16` is not main.** The branch's old even stepping is 2.4 ms slower than main itself (25.9 vs 23.5), so
  the "-5.8 vs old steps" column overstates the win. Likely the old stepping without the 160-step cap (rays now go
  further), but that's a guess. Main against the branch is the number to quote.
- Storm gains least (-2.35): its sky is mostly weather volume and cloud, not empty air.

**What's left once the march is cheaper** (plain, branch, new steps, GPU ms, against 20.1):

| `-skyoff` | GPU | saves |
|---|---|---|
| 1 (no cloud march) | 8.6 | 11.5 |
| 2 (no far clouds) | 19.75 | 0.35 |
| 4 (no sky colour) | 18.9 | 1.2 (rounds 20.3 / 17.5, noisy) |
| 8 (no weather volumes) | 19.35 | 0.75 |

The cloud march is still 11.5 of the sky's 13.4 ms. Far clouds, sky colour and weather volumes are under 1.5 ms each.
Next target is still inside the march (cost per step, or fewer steps inside cloud), not the other parts.

**Sunset** (`-benchhour 17.6`, sun about 6 degrees up), same view: old steps 24.75, new 20.5 (x2 each). Facing west
into the sun (yaw 270, pitch -5, x1 each): main 23.3, old steps 24.5, new 23.8. **Facing the low sun the new path is
no faster than main** (one round each; worth a second look if sunsets matter). Full-resolution crops of the sunset sky
show **no banding** on either path. The new path adds a faint grain at cloud edges (the per-pixel stride variation);
easy to miss at 1:1.

**Steps per pixel** (`-skyoff 32`, shots): old steps are red over the whole sky; new steps are yellow-green with green
around cloud. Noon and sunset look the same. Shots are in the laptop's `results/q64-shots/` (no picture hosting).

**Freeze: the display explanation is wrong.** 12 of 37 games here froze at the Summit, for 112 to 1586 s, on one
frame 0.5-8.5 s into settling. The game's own Net status lines stop for the same span (947 s, 931 s, ...), so it's a
real stall, not a timer glitch. Main, old steps and new steps all froze; the one no-sky run didn't (one sample). The
keepawake helper was running (checked: it holds the display on while the bench lock is held), and the System log has
no power, display or driver events in the whole 19:18-22:46 window. So 8078cce6's "display turning off" verdict is
withdrawn too. The numbers above are unaffected (the runner measures after settling); the freezes cost hours.
Next on the laptop: sample the game's CPU time and the GPU's load every few seconds during Summit runs, so a stall
shows whether the game is busy (a CPU loop), waiting on the GPU, or idle. Still no stack: open to suggestions.

Cost: this job about $3 (laptop session 0a48ccdb); laptop total $660.

## 2026-11-08 Job 33 part 3: lava plates and sea swells cost nothing measurable, but the plates may not be drawing (q63.sh lava, q61.sh swells)

Profile builds, 1920x1080, `-gfx High`, `-weatherseed 4`, uncapped, noon, a fresh game per run, ABBA. **0 frames over 5 s in the last ~50 min of unattended runs (16:48-17:13), after the keepawake fix** (see the correction below).

### Lava plates (water/lava-plates 53582b9b against main 46012623)

- **The view:** a shot-list scout of 17 views (q63.sh scout) picked 7 m north-east of the MagmaSerpent (-206,-2124), facing north-east, pitch 75. Lava fills about half the frame. The runner's own spot stop there put the camera in a rock face, so these runs use shot-list sessions with `-perflog`: 40 s fill, then 4 lines of 6 s, the same view each line.
- **GPU ms, mean of 4 lines:** main 6.33 / 6.27, plates 6.32 / 6.35 (two rounds each, second round 2 h after the first round's 6.39 / 6.40). **No cost.** Main thread 10.1-10.3 ms both.
- **But the shots of main and plates look the same:** flat orange, no plates or glowing melt (`results/q63-lavashots/q63-lava-*-1/s4.png`). Either the plate pattern is too fine to show from ~15 m at High, or the branch's lava shader isn't on this crater's lava (e.g. only on lava rivers or another material). **Worth a look on the branch before reading "no cost" as the answer.**

### Swells at sea (water/swells 098ddffd against main and `-noswells`)

- **The view:** the bench's Beach place (400,300) turned out to be a sandy canyon with an inlet at every yaw (q63.sh beachscout), so every earlier "beach" number was measured with no open sea in view. These runs stand at FishingVillage (391,-663), wading at sea level, facing south (`-benchview 180,5`), with water over the lower half of the frame and the far shore beyond. The storm shot shows a breaker.
- **GPU ms, mean of 2 rounds:**

| Weather | Main | Swells | `-noswells` | Δ swells vs main |
|---|---|---|---|---|
| Clear | 21.95 | 22.15 | 21.8 | +0.2 (noise) |
| Storm | 24.45 | 24.95 | 24.1 | +0.5 (noise-sized; rounds 23.8-25.1) |

- **No measurable cost.** Main thread 13-15.9 ms, the same across variants. The Clear set was rerun at 17:00 after two runs froze at 16:00 (the display; see the correction).

### Job 33 done, except `water/river-flow` (not pushed yet)

| Branch | Cost |
|---|---|
| grass/clumps | **+1.1 ms GPU** (meadow, full screen) |
| night/blue-moon | +0.2 (noise) |
| refactor/pose-by-size | not cheaper (CPU; see part 1) |
| water/glitter-grid | 0 |
| water/swells | 0 at the lake, +0.2 / +0.5 at sea (noise) |
| water/lava-plates | 0, but see above: the plates may not be drawing |

Cost: laptop CSV total $657.

## 2026-11-08 Correction to the freeze verdict: it froze in daylight, and the likely cause is the display turning off (bench fix pushed)

- **This morning's verdict ("the laptop overnight") was wrong.** Job 33's FishingVillage beach runs froze at 16:00 (a 35 s frame) and from 16:01:33 to 16:27:48 (**one 1573 s frame**, nothing logged in between). Builds: water/swells 098ddffd built with today's runner (m4). So it's not that runner's age, not main's code, and not the hour.
- **What the freezes have in common: nobody was using the laptop.** Overnight, and 16:00-16:27 this afternoon. The clean runs (q62 at 10:49-11:15, the 15 Summit sessions) were while someone was.
- **The bench's keepawake helper didn't hold the display for the q-scripts.** It sets `ES_DISPLAY_REQUIRED`, but it only stays alive while a Punchy game runs or bash runs `florabatch|benchrun|bench.sh`. The queue scripts (q5x/q6x.sh) never matched, so the helper quit at the first 30 s check between two games. After that, the display turned off at its 15 min idle timeout (read with powercfg, not changed) and the game's frame blocked until someone came back. Windows' event logs show nothing either way.
- **Fix** (b/bench-stress ebd22ef5): keepawake also holds while the bench lock (`results/.lock`) exists, which is the whole of any queue script. No power settings changed.
- **Not proven yet:** I haven't turned the display off on purpose to reproduce it (that's a power setting). The next unattended runs are the test. If a frame over 5 s shows up again, this is wrong and I'll say so.
- **Data affected:** the beach Clear round 2 runs (rerunning now). Every frozen run so far was either rerun or flagged as void.

## 2026-11-08 Job 32 (refactor 3.4): the sky costs 15-19 ms GPU at the Summit; Snell's window saves 23-29 ms under water (q60.sh, third try)

- **Builds:** Profile builds of main 46012623 (m3: today's runner, with `-benchnosky`) and water/snells-window 31b890be.
- **Runs:** 1920x1080, render scale 1, `-gfx High`, `-weatherseed 4`, uncapped, noon, a fresh game per run, 12:40-14:30. 2 rounds each, the second in reverse order. 0 freezes, 0 crashes, 0 exceptions.
- **Why a third try:** `-benchnoshader Sky` never removed the sky (it's the scene's skybox material, not a renderer), so the earlier "no sky" runs were void. `-benchnosky` sets the skybox to none and clears to a flat colour; the log confirms "off skybox Sky (Punchy/Sky)" and the shot shows a flat blue with no clouds. The second try's native crash (dungeon generation, overcast round 2) didn't recur.

### A. Sky by weather: the Summit, facing out, camera pitched up 10° (sky ~2/3 of the screen)

| Weather | GPU ms | Sky cost (− no sky) | CPU ms | fps | 1% low |
|---|---|---|---|---|---|
| No sky (`-benchnosky`) | 6.8 | 0 | 10.8 | 92.3 | 70.0 |
| Clear (forced) | 21.5 | **14.7** | 23.1 | 43.4 | 29.9 |
| Plain (seed 4's own: partly cloudy) | 23.1 | **16.3** | 24.1 | 41.5 | 30.9 |
| Overcast (forced) | 23.2 | **16.4** | 24.8 | 40.5 | 28.5 |
| Storm (forced) | 25.6 | **18.8** | 26.8 | 37.3 | 25.2 |

- **The sky is ~70% of this frame's GPU time, and most of it is there even in clear weather.** Clouds add only 1.6-4.1 ms on top of a clear sky's 14.7 ms. So fewer clouds (Zach's question) is a bit cheaper, but clearer weather alone won't fix it: the base per-pixel cost of the sky shader is the problem, not the cloud count.
- **RenderDoc** (one capture each, replay times ~3x inflated): the skybox draw is one full-screen draw of 22.0 ms (Clear), 23.5 ms (plain), 24.1 ms (Overcast) of 51-53 ms frames: 43-45%. The same order as the live runs.
- CPU ms rises with the GPU because the main thread waits on the GPU; it's not CPU work in the sky.
- **Ways to cut it** (for the rendering lane): render the sky at half or quarter resolution and upsample (the clouds are soft); stop the march early on a clear ray (the early out only fires once a cloud turns opaque); fewer steps toward the horizon; or cache the sky into a cubemap and refresh it a few faces a frame, since it changes slowly.

### B. Under water: Snell's window + the sky skip

| Spot | Main GPU | Snell GPU | Δ GPU | Main fps / 1% low | Snell fps / 1% low |
|---|---|---|---|---|---|
| Job 29's lake spot, under water (pitch −35, looking up) | 34.5 | 11.5 | **−23.0** | 26.2 / 14.7 | 62.2 / 25.1 |
| 12 m east of the pillar | 39.5 | 10.8 | **−28.7** | 23.5 / 12.6 | 64.8 / 26.2 |

- **This is the leftover underwater cost from jobs 29-31: it was the sky, drawn behind the water's underside.** The branch returns the fog colour for sky pixels under water, and the frame drops to ~11 ms. Slow frames (>33 ms) go from ~340 to ~6 per run.
- **It looks different too:** main shows a fogged, flat ceiling; the branch shows the rippled surface from below with the bright window above (shots `results/q60-shots/under-main` and `under-snell`). Whether that's the intended look is for Zach; the cost says merge.

Cost: laptop CSV total $653.

## 2026-11-08 Freeze A/B (q62.sh) and Job 33 part 2: clumps, glitter, swells at the lake (q61.sh)

### The freeze: not the runner, not main's code; it hasn't come back since ~09:00

- **Runs (10:49-11:15):** job 29's lake spot (-1624,-488), where main froze 2 of 2 overnight. Profile builds, 1920x1080, `-gfx High`, `-weatherseed 4`, uncapped, noon, a fresh game each.
  - `m`: main 46012623 built 04:18 with the runner of then (the build that froze overnight).
  - `m2`: the same main built 10:11 with today's runner.
  - `j30`: job 30's 346cf4d9 with the same runner as `m`.
  - Each with the bench route's spot stop and (m, m2) without the route at all: `-goto -1624,-488` and a 90 s shot list, as the player lane tried. Order m/m2/j30 route, m/m2 goto, then reversed.
- **Result: 0 freezes in 10 sessions.** The longest gap between the game's own "Net status" lines (logged every ~10 s) is 17-18 s, at load, in every session; none of the runner's ">5 s frame" lines. The spot stop reads the same in all 6 route runs: 34.6-36.2 fps, GPU 26.5-27.1 ms, worst frame 46-82 ms.
- With the 15 clean Summit sessions since 09:00 (m2, m3 rerun of job 32, the freeze hunt), **nothing has frozen since ~09:00 on any build, the 04:18 build included.** Every freeze was between ~04:20 and ~08:40.
- **So it's the laptop in those hours, not main's code, not the bench runner and not an edit on this machine** (the build checkout is clean; the runner is committed, 8cb2b066; the `m` build froze then and runs clean now). Windows' System, Application and Defender logs show nothing in those windows; something scheduled overnight (an update scan, indexing, a driver) stalling the GPU or the disk is the best guess. Matches the other computer's main not freezing.
- **What I'll do:** the bench runner keeps logging any frame over 5 s and caps settling at 0.25 s a frame, so a freeze can't eat a stop silently again. If one shows up tonight I'll note the time and look again at the event logs (read only).

### Job 33 part 2

GPU and CPU ms from the Profile timer, mean of 2 rounds (ABBA); main / render thread ms from the runner.

| Branch | Where | Main | Branch | Δ GPU | Δ main thread |
|---|---|---|---|---|---|
| `grass/clumps` d6fee299 (vs `-grassclumps 0`, same build) | Meadow, `-place meadow`'s own finder | GPU 11.3, CPU 17.4, 57.8 fps | GPU 12.4, CPU 18.4, 54.4 fps | **+1.1 ms** | +0.55 (13.65 → 14.2) |
| `water/glitter-grid` 17c1b431 | job 29's lake shore | GPU 26.9, 35.6 fps | GPU 26.5, 35.8 fps | −0.4 (noise) | 0 |
| `water/swells` 098ddffd | job 29's lake shore | GPU 26.8, 35.9 fps | GPU 26.9 (−noswells 27.0), 35.5 fps | +0.1 (noise) | +0.4 |

- **Clumps cost +1.1 ms GPU** in a full-screen meadow (over the +0.5 ms flag) and slightly lower 1% lows (20.9 vs 25.1 fps). RenderDoc, one capture each: opaque pass 19.8 vs 19.3 ms, depth-normal prepass 12.2 vs 11.7 ms (replay times, ~3x inflated), so the extra cost is split about evenly between the two passes that draw the grass; the draw counts are the same (941 vs 974). Shot: `results/q61-shots/clumps-clumps/place.png` looks right (field and the deer in frame).
  - A cheaper clump would skip the depth-normal prepass for grass (it draws everything opaque twice, see job 31) or use fewer blades per tuft at range.
- **Glitter grid: no cost**, as expected.
- **Swells at the lake: no cost** (lakes get only the new still shore line).

### Still void, rerunning

- **Swells at the beach:** void again. The Beach place faces inland: the shot is a sand dune face with the sea only at the bottom-left corner, so Clear and Storm read the same (76.5-77.2 fps, GPU 10.6-10.9 ms, all variants). Next try turns the camera 180° from the place's yaw (runner: `-benchview place+180,8`) and checks the shot before the timed runs.
- **Lava plates:** void. The spot 45 m south of the MagmaSerpent lands among the rim boulders; the shot is rocks with a sliver of lava in one corner (main 101 fps / GPU 4.7 ms, plates 96.7 / 5.0 ms: +0.3 ms on almost no lava pixels). Next try picks the spot from a few candidates by their shots first.
- **`water/river-flow`:** not pushed yet; I'll add it when it is.
- **Job 32's third run (sky by weather with `-benchnosky`, Snell's window)** starts now.

Cost: laptop CSV total $652.

## 2026-11-08 Job 31 (refactor 3.5c): close-up shadow range 25 / 50 / 75 m, static vs animated (q59.sh; b/bench-stress 4b721ea4 for review)

- **Build:** Profile build of refactor/flora-static 5fa346f3 (rebuilt so the bigtown stop takes `-benchview`).
- **Runs:**
  - 1920x1080 set explicitly, render scale 1, `-gfx High` (view 1.3, detail 1.5, shadows 1.4, 4 cascades), `-weatherseed 4`, uncapped, noon.
  - Spots: bigtown (2972,-885) and job 25's dense forest (spot 1740,3355).
  - `-shadownear 25 / 50 / 75`, each static and animated (`-nostaticflora`), 2 rounds, the second in reverse order.
  - Each round also has one `-benchnoshadows` run per variant. The shadow pass = GPU minus GPU without shadows.
  - Then one Profiler capture per range, variant and spot (SysMs).
  - 32 sessions (16 runs, 12 captures, 4 view runs whose shots were lost to a missing folder), 0 crashes, 0 exceptions.

### What `-shadownear` actually changes at High

- Trees cast real-time shadows to `min(Trees.ShadowCastDistance 60, URP shadow distance 50 x 1.4 = 70, NearRange)`. Shrubs stop at their own 40 m.
- **So `-shadownear 75` is really 60 m for trees.** 50 → 75 adds only the trees from 50 to 60 m.
- **A gap at 75:** the far cache starts at NearRange − 12 m = 63 m, but real-time tree shadows end at 60 m. Trees 60-63 m out would cast no shadow at all.
- **To widen past ~60 m** (and past 70 m at High), `Trees.ShadowCastDistance` and the URP shadow distance have to rise with it.

### Results (GPU ms, Profile timer; mean of 2 rounds)

| Spot | Range | GPU static | GPU animated | Shadow pass static / animated | Frame median | Render thread | Main |
|---|---|---|---|---|---|---|---|
| Big settlement | 25 | 17.25 | 17.5 | 0.65 / 0.6 | 20.3 / 20.25 | 6.7 / 6.7 | 11.25 / 10.9 |
| Big settlement | 50 | 17.75 | 17.8 | 1.15 / 0.9 | 20.45 / 20.5 | 6.6 / 6.7 | 10.85 / 11.1 |
| Big settlement | 75 (= 60) | 17.55 | 17.5 | 0.95 / 0.6 | 20.5 / 20.5 | 6.85 / 6.95 | 11.15 / 11.3 |
| Big settlement | no shadows | 16.6 | 16.9 | | 19.5 / 19.55 | 5.55 / 5.5 | |
| Dense forest | 25 | 14.9 | 14.7 | 2.7 / 2.45 | 17.05 / 17.1 | 5.45 / 5.45 | 10.95 / 10.9 |
| Dense forest | 50 | 15.45 | 15.35 | 3.25 / 3.1 | 17.75 / 17.8 | 5.35 / 5.3 | 10.95 / 10.95 |
| Dense forest | 75 (= 60) | 15.05 | 15.15 | 2.85 / 2.9 | 17.8 / 17.8 | 5.3 / 5.35 | 11.2 / 11.2 |
| Dense forest | no shadows | 12.2 | 12.25 | | 15.6 / 15.5 | 5.3 / 5.25 | |

- **25 → 50 m costs about +0.5 ms GPU** at both spots, static or animated. That's +0.3-0.5 ms on the shadow pass and +0.15-0.7 ms frame median.
- **50 → 75 m (really 60) measures nothing further:** GPU at 75 is at or below 50 at both spots (0.2-0.4 ms lower), inside the round-to-round spread.
- **The static variant doesn't win back shadow cost:** static and animated are within 0.25 ms of each other at every range.
- **Whole shadow cost (25 m):** 0.6 ms GPU in the town and 2.5-2.7 ms in the forest, plus 1.1-1.2 ms on the render thread in the town (6.7 vs 5.5).

### From the captures (one per range and variant)

| Spot | Range | Shadow casters (Unity counter) | URP shadows CPU ms, all threads / main | SetPass static / animated |
|---|---|---|---|---|
| Big settlement | 25 | 746 | 3.54 / 0.10 (animated 3.42) | 470 / 447 |
| Big settlement | 50 | 786 | 3.76 / 0.10 (3.59) | 468 / 451 |
| Big settlement | 75 | 802 | 3.74 / 0.10 (3.66) | 468 / 451 |
| Dense forest | 25 / 50 / 75 | 327 | 1.65-1.70 / 0.09 | 447 / 434 |

- Unity's shadow caster counter doesn't see the flora's indirect shadow draws (the forest stays at 327 at every range). The town's +40 / +56 casters are the kit and props that come inside the wider shadow range.
- URP's shadow work is on the render and worker threads: +0.2 ms in the town at 50 m, flat in the forest.
- Static adds 13-23 SetPass calls (as job 28 found).

### Shots (bigtown, 17:00, static, `-benchview <yaw>,8`, one per yaw and range: `results/q59-shots/y<yaw>-near<n>/`)

- **The street view is yaw 180:** it looks down the road that leaves the square, with houses on both sides and towers on the left. Yaw 0 and yaw 90 face across the square to the houses; yaw 270 faces into the sun.
- **At this view, 25 and 75 m look the same.** The near shadows of houses and props at 20-60 m are already drawn by the far shadow cache at 25 m, and nothing in frame changes between ranges. What the wider range adds isn't visible from the square at 17:00. A view down a tree-lined path, or the forest spot, would be the place to judge it.

### Per-pass GPU split from RenderDoc (q59r.sh, rdpasses.py)

- **Captures:** 7 frames.
  - Town: bigtown, 25 m, ×3.
  - Forest: spot 1740,3355, 25 m, ×3.
  - Under and shore: job 29's lake view, on 346cf4d, ×1 each.
- **Method:** each event's GPU duration (`EventGPUDuration`, median of 3 replays), summed under Unity's pass markers.
- **Replay inflates every draw.** Totals read 44.6 ms (forest), 53.0 (town), 69.8 (shore) and 63.7 (under), against 13.9 / 16.5 / 23.2 / 32.9 ms in the runs: about 3x, and 1.9x under water, where there are few draws. So the table gives each pass's share of the replay frame. The 3 captures per spot agree within 1%.

| Pass | Forest | Town | Shore | Under water |
|---|---|---|---|---|
| Opaque (`DrawOpaqueObjects`) | 46% (flora indirect 23%, SRP-batched terrain/props 23%) | 52% (batched 37%, indirect 15%) | 37% | 12% |
| Depth-normal prepass | **33%** | 22% | 16% | 7% |
| Main light shadow map | 8% (326 draws, 296 indirect) | 4% (747 draws, 688 indirect) | 2% | 1% |
| Skybox (1 draw) | 3% | **13%** | 6% | **48%** (30.8 ms in replay) |
| Transparent (water etc.) | 2% | 2% | **34%** | 29% |
| SSAO, bloom, the rest | under 2% | under 2% | under 2% | under 2% |

- **The depth-normal prepass costs two-thirds as much as the opaque pass itself** in the forest (33% against 46%), and 22% in the town. Everything opaque is drawn twice, the second time for its normals (SSAO, SSR). That's the biggest single target these captures show, bigger than shadows. A depth-only prepass (no normals), or dropping it where SSAO/SSR aren't needed, would be worth a job.
- **The shadow map is 4-8%** in these captures. That agrees with the 25 m shadow pass from subtraction above (0.6 ms town, 2.5-2.7 ms forest), allowing for replay inflating the many small indirect shadow draws differently.
- **The sky is one draw, and pixel-heavy.**
  - 13% of the town frame (wide open sky at bigtown).
  - **48% of the underwater frame:** the camera looks up through the surface and the sky shader runs behind the water on every pixel.
  - This answers job 30's open question (the underwater view still read 27 ms with water, terrain, flora and grass off): it's the sky. Job 32's rerun measures it properly with `-benchnosky` (a removed skybox: `-benchnoshader Sky` turned out not to remove it, see Job 32).
- Top single draws (in `results/q59r-passes.txt`):
  - Forest: indirect flora draws at 0.25 ms each (4833 indices x 109-113 instances).
  - Shore: the water surface.
  - Under water: the skybox.

**Cost:** laptop session 0a48ccdb, 2026-11-07 and 08: $35 equivalent so far across jobs 28-33 (`COSTS/laptop.csv`).

## 2026-11-08 Freeze, update: runner, uncommitted edits, or the laptop? An A/B is queued (q62.sh)

On the suspicion that it's the bench runner or uncommitted edits on this laptop:

- **The build checkout is clean.** `~/Projects/Punchy` has only two untracked files, `.vsconfig` and `Assets/Resources.meta` (dated Oct 27 and 29).
  - A build adds exactly `BenchmarkRoute.cs` and `BProfileTools.cs` from `b/bench-stress` and removes them afterwards. `BProfileTools.BuildDev` is a plain `BuildOptions.Development` build with no profiler autoconnect.
  - So the runner, which does carry uncommitted edits, is the only thing these builds add to main.
- **Which runner each build carries** (fingerprinted from the log strings in its `Assembly-CSharp.dll`):
  - main `m` (04:18) and job 30's `346cf4dl` (03:06) carry the same runner.
  - `346cf4dl` ran the lake spot cleanly at 03:15. `m` froze there and at the Summit.
  - `m2` (10:11, today's runner) has run 8 Summit sessions since 10:15 without a freeze, including the 4 tries meant to catch it with a Profiler capture.
- **Freezes aren't tied to the jump.** The glitter build logged a 135 s frame while settling and a 447 s frame 19 s into the measured part (frame 622).
- **Freezes so far all fell between about 04:20 and 08:40.** Nothing froze from about 09:00 on (pose, blue moon, freeze hunt), on any build.
  - The Windows System, Application and Defender logs show nothing for those windows: no power or display events and no scans.
- **The A/B (q62.sh, next after the Job 32 rerun):** at the lake spot, a fresh game per run, two rounds:
  - main `m` (the build that froze) and `m2`, each with the bench route and without it (`-goto -1624,-488` plus a 90 s shot list);
  - `346cf4dl` with the route.
  - A freeze reads from gaps between the game's own "Net status" lines, so it's measured the same way with or without the runner.
  - If nothing freezes in daylight, it's the laptop overnight, not the code. If only `m` freezes, it's the runner of 04:18, and today's runner has already fixed it.
- **Lava, third try:** VolcanoCone isn't a DebugControls place on this island at all. It now uses a spot 45 m south of the MagmaSerpent on the crater floor (-211,-2129), looking down.

## 2026-11-08 Job 33 (part 1): blue moon and pose-by-size; swells voided (q61.sh)

Profile builds, 1920x1080, render scale 1, `-gfx High`, `-weatherseed 4`, uncapped, a fresh game per run.

### Blue moon (night/blue-moon 7be628b2 against main 46012623, M B B M)

- **Setup:** the Summit at hour 0, Clear forced, `-bluemoondays 0`. The camera is aimed at the blue moon from `DayNightCycle.BlueMoonDirection` and re-aimed once the hour is set.
  - The shot (`results/q61-shots/bluemoon-blue/place.png`) has the moon large in frame, its glow and the small white moon beside it. The player is partly in front.
- **Cost:** GPU main 21.9 / 21.5 ms, blue 21.9 / 21.8. Frame median 22.4 / 22.1 against 22.4 / 22.4. 1% low 34.8 / 34.1 fps against 34.5 / 34.9.
  - **So the blue moon costs at most +0.2 ms GPU, inside the round-to-round spread.**
- These 4 Summit runs (m2 builds) didn't freeze. No frame over 5 s was logged.

### Pose by size (refactor/pose-by-size dcd0318d against main, `-perflog` shot-list sessions, A B B A)

Pose job median ms (median of the 5 perflog lines) and creatures posed per frame:

| Spot | main r1 | size r1 | size r2 | main r2 |
|---|---|---|---|---|
| Meadow (`-wildcap 2000`) | 7.67 ms, 140 posed | 7.73 ms, 133 | 8.90 ms, 157 | 7.71 ms, 136 |
| Mountains | 2.33 ms, 31 posed | 2.68 ms, 41 | 2.91 ms, 44 | 2.63 ms, 38 |

- **Pose by size is not cheaper.**
  - Mountains: +0.3 ms on the median, posing 41-44 creatures a frame against 31-38.
  - Meadow: about level in round 1, +1.2 ms in round 2 (157 posed against 136).
- Pose job worst frames are about the same: 4-11 ms on both.
- It poses more creatures per frame, not fewer, so whatever it skips by size, it re-poses more often elsewhere. The "moved on" count drops slightly (mountains 40-46 against 41-52).

### Void, being rerun

- **Swells (beach clear and storm):** the Beach place's camera looked down at a sand slope with no sea in frame, so the swells numbers don't measure the water. They're rerunning with `-benchview place,8` (the place's own yaw, out to sea).
- **Lake swells and glitter:** frozen runs (see the freeze addendum). Rerunning on m2 builds.
- **Lava and clumps:** the place names weren't found (fixed in the runner). Rerunning.

## 2026-11-08 Freeze addendum: not just the Summit; Job 33 lava rerun (q61.sh)

- **The freeze also hits job 29's lake spot** (-1624,-488) in the bench route. It isn't specific to the Summit or to main.
  - Lake: main 2 of 2 runs, water/swells 098ddff 2 of 2 (one past the 900 s timeout), water/glitter-grid 17c1b43 2 of 2 (a 447 s frame inside the measured part, and one timeout).
  - The same build with `-noswells` did not freeze in 2 runs.
  - The beach runs, and the pose shot-list sessions (`-shotlist`, not the route), did not freeze.
  - It fits the player lane's note: something in the bench route plus a jump. Job 29 and 30 builds (a21cb739, 346cf4d9) ran this lake spot cleanly, so the trigger arrived on main since then.
- **Freeze hunt next:** `q60.sh freeze` takes a Profiler capture from just before the jump (`-profilestop place <raw> -profilearrive`), and `SysMs.Worst` lists the longest frame's main-thread samples. That names the system or script.
- **Job 33 lava:** every run was skipped ("couldn't get there"). The runner only searched `DebugControls.locations`, and `VolcanoCone:centre` lives in `centres`. Fixed in the runner; rerunning on fresh m2 builds.
- **Job 33 still usable:** swells at the beach (clear and storm), and the pose shot lists. Glitter and lake swells get rerun after the freeze is found.
- **Laptop order:** clumps (running), Job 31 shots, blue moon, Job 31 RenderDoc passes, freeze hunt, lava, Job 32 rerun.

## 2026-11-08 Job 32 interim: main 46012623 freezes at the Summit place; Job 32 rerunning (q60.sh)

- **Main freezes at the Summit.** In 7 of 13 sessions at `-benchplace Summit` (-2446,1154), main 46012623 froze on the first frame after the jump, as streaming finished (frame ~110, about 33 s in).
  - The freeze lasted 5 min 45 s (04:22:48 to 04:28:33 in `q-q60-sky-plain-cs100-1.log`), 11 min in a RenderDoc session, and 13+ min (past the 900 s timeout) in one Clear session.
  - It hit all 4 runs without forced weather (plain, `-benchnoshader Sky`), and 3 of 8 with `-benchweather` forced.
  - No exception was logged and the game didn't crash. It carries on after the freeze. The last lines before the freeze are colossi placement (MagmaSerpent made solid), `Weather: forced`, and a JobTempAlloc leak warning.
  - **For whoever owns the Summit / weather / colossi code:** this looks like a long main-thread loop. Repro: a Profile build of 46012623, `-benchroute -benchstops place -benchplace Summit -benchview place,-10 -gfx High -fpscap 0 -weatherseed 4 -time 12`.
- **What was lost:** the plain and no-sky runs measured 1 frame each (the freeze used up the stop). Clear round 1 timed out. The 3 RenderDoc captures froze before they were taken, so part b never ran.
- **What's usable now:** Clear (round 2), Overcast and Storm (2 rounds each). GPU at the Summit, looking up: Clear 22.5, Overcast 23.8 / 24.1, Storm 26.3 / 26.0 ms. Overcast and Storm also have 15-35 slow frames and a 0.5 s worst frame. There's no baseline without the sky yet, so no sky cost.
- **Runner fix (b/bench-stress, uncommitted until a build compiles it):** while settling, a stop's clock now counts at most 0.25 s a frame, so a freeze no longer uses up the measured part. Any frame over 5 s is logged ("BenchRoute: <stop>: a N s frame ..."). `lib.sh` takes `RUNTIMEOUT` (default 900); the Summit sessions get 1800.
- **RenderDoc fix:** qrenderdoc's `--python` never ran a script on this laptop because RenderDoc's first-run prompts (analytics, tips) block it, and the earlier passes run hung for an hour. Set in qrenderdoc's `UI.config`: analytics opted out, tips marked seen, update checks off. `rdpasses.py` now always exits and writes any error to its output. The 7 Job 31 captures (town x3, forest x3, under, shore) are fine and get analysed next (`q59r.sh passes`).
- **Order on the laptop:** Job 33 (swells, glitter, lava, pose, clumps), then Job 31 street shots, Job 33 blue moon, Job 31 RenderDoc passes, and the Job 32 rerun (a, ard, b).

## 2026-11-08 Job 30 (refactor 3.4): water layer skip A/B, and the underwater frame without water (q58.sh)

- **Builds:** A = refactor/water-costs a21cb739 (the job 29 build), B = 346cf4d9 (skips zero-weight layers). Profile builds.
- **Runs:** 1920x1080 set explicitly, render scale 1, `-gfx High`, `-weatherseed 4`, uncapped, a fresh game per run, A B B A. 24 sessions, 0 crashes, 0 exceptions.
- **Spots:**
  - Job 29's lake spot (-1624,-488), from the shore and under the water.
  - The route's river stop (-168,392), and `-benchplace Beach` for the sea (400,300, facing out to sea).

### A and B: old against new (GPU ms, Profile timer; rounds 1 / 2)

| Spot | A (a21cb739) | B (346cf4d9) | B − A | Frame median A → B |
|---|---|---|---|---|
| Lake, shore | 28.75 (28.6 / 28.9) | 26.7 (26.9 / 26.5) | **−2.05** | 27.85 → 25.75 |
| Lake, under | 39.35 (39.9 / 38.8) | 35.4 (35.7 / 35.1) | **−3.95** | 40.15 → 35.35 |
| Sea (Beach) | 11.05 | 10.95 | −0.1 (noise) | 13.4 → 13.15 |
| River | 14.7 | 14.75 | 0 | 18.5 → 18.35 |

- **The layer skip is a real win at the lake:** −2.05 ms GPU from the shore (about 45% of job 29's ~4.5 ms "rest of the water") and −3.95 ms under.
  - The rounds don't overlap.
  - Main thread (13.6-15.1 ms) and render thread (3.7-5.5 ms) don't change.
- **River:** no change, as expected.
- **Sea:** no measurable change from the Beach view. Water covers less of the screen there, and the frame is 11 ms GPU.

### C. The underwater view without water (B only; rounds 1 / 2)

| Variant (all with water off) | GPU ms | vs water off |
|---|---|---|
| water off | 28.95 (29.0 / 28.9) | |
| + terrain off (`-benchnoshader Water,Terrain`) | 28.55 | −0.4 |
| + flora off (`Water,Flora`) | 27.55 | −1.4 |
| + terrain, flora and grass off | 26.9 | −2.05 |
| 12 m east of the pillar, plain | 39.6 (39.3 / 39.9) | (plain at the pillar: 35.4) |
| 12 m east of the pillar, water off | 32.4 (33.1 / 31.7) | |

- **Terrain, flora and grass together are only ~2 ms of the 29 ms.**
- **The pillar isn't the cost:** away from it the frame is higher, not lower.
- **What's left at 27 ms:**
  - With water, terrain, flora and grass off, the screen is almost all sky and clouds seen through the underwater fog, plus the pillar and the player (shot `q58-shots/c-wall.png`).
  - So the most likely cost is the sky shader (clouds) and the full-screen passes after it. Job 29 measured fog and tint as ~0 ms.
  - Not yet proven: `q58.sh sky` (sky off, post off, shadows off, all with water off) is queued after job 31's RenderDoc captures. The job 31 under-water RenderDoc capture also splits this frame by pass.
- Shots: `results/q58-shots`. Logs: `results/q58logs` on the laptop.
- Cost: this session so far (jobs 28-30): 264 calls, peak 260k context, $19.4 (usage_log with ~/.claude-pro-2 added).

## 2026-11-08 Job 28 (refactor 3.5): static flora for bigger cities (q56.sh, q56b.sh, q56frames.py; b/bench-stress 5c97ef08 for review)

- **Build:** Profile build of refactor/flora-static 5fa346f3 (draws grouped by material; `-nofloradetail`). The build log says `563 of 1088 variants never move, 694018 LOD0 vertices static vs 1622264 moving`.
- **Runs:**
  - 1920x1080 set explicitly, render scale 1, uncapped, `-weatherseed 4`.
  - A/B (part A, B): bigtown + Tors in one game, order static, animated (`-nostaticflora`), no detail (`-nofloradetail`), no detail, animated, static; then static and animated once each with `-benchnoshadows`.
  - C/D: a fresh game per run, order static, animated, animated, static.
  - Then one Profiler capture per variant and stop (q56b), for SetPass and draws: the Profile build's render counters read invalid in the route.
  - 20 sessions, 0 crashes, 0 exceptions.
- **New on the runner (b/bench-stress 5c97ef08):**
  - Stops `townjump`, `townenter` and `towncross` in the biggest settlement (2972,-885, 0 water on the way in along 0.88,-0.47).
  - `-benchframes <folder>`: every measured frame to a CSV, with whether the frame drew a far shadow cache slice (FloraSystem's private `cacheStep`/`CacheRedraws`, by reflection).
  - FrameTiming lags 3 frames here. Its stamps run on another clock base, so q56frames.py matches them to frames by lining up frame lengths (correlation 0.56-0.70 in all 4 runs).

### A. Grouped draws: static vs animated

| Scene | Variant | GPU ms (rounds) | Render thread ms | Main ms | Shadow pass ms | SetPass (capture) | Instanced draws (capture) |
|---|---|---|---|---|---|---|---|
| Big settlement | static | 16.45 (16.3 / 16.6) | 5.35 | 9.25 | 1.15 | 381 | 9,043 |
| Big settlement | animated | 16.75 (16.8 / 16.7) | 5.55 | 9.4 | 1.35 | 365 | 8,393 |
| Tors | static | 14.05 (14.3 / 13.8) | 3.35 | 9.4 | not measurable | 243 | 9,310 |
| Tors | animated | 14.25 (14.2 / 14.3) | 3.4 | 9.35 | not measurable | 231 | 8,184 |

- **Against job 26:** static now reads 0.2-0.3 ms less GPU than animated (job 26: −0.2 noise at the town, −0.1 at the Tors, at 1440p pixels).
  - The town's render thread is 0.2 ms lower with static. That is the only gain larger than its round-to-round spread, and it's small.
  - The GPU gap is the same size as the spread between rounds (up to 0.5 ms at the Tors), so I'd still call it within noise.
- **The split still costs passes:** with the static variant on, SetPass is +16 at the town and +12 at the Tors, and instanced draws are +650 / +1,126. One capture each, so these are indicative.
- **Shadow pass:** at the Tors the no-shadow runs read higher GPU than with shadows (14.3 / 14.6 vs 14.05 / 14.25), so the pass can't be split there on this laptop.

### B. Bake ceiling (`-nofloradetail`)

| Scene | Static | No detail | Saved |
|---|---|---|---|
| Big settlement | 16.45 | 16.25 (16.3 / 16.2) | 0.2 |
| Tors | 14.05 | 13.75 (13.5 / 14.0) | 0.3 |

- Baking the procedural weathering, wood, cloth and strata detail could save at most 0.2-0.3 ms GPU here, even at the rock-heavy Tors.

### C. First approach

- **townjump** (800 m out, jumped into the middle 15 s before the end):

  | Run | Frames over 50 ms after the jump | Worst | Frames over 33 ms in the 5 s after |
  |---|---|---|---|
  | static 1 | 53, 63, 55 (2.6-3.3 s after) | 63 | 10 |
  | animated 1 | 68, 66 (2.6-2.8 s after) | 68 | 9 |
  | animated 2 | 62 (2.7 s after) | 62 | 11 |
  | static 2 | none | 50 | 10 |

  - There is no first-use stall from the static variant: both variants show the same ~10 slow frames 2.5-3.5 s after arriving, so the cost is streaming the town in, not a shader warm-up.
- **townenter** (walked in at 6 m/s from 400 m out):
  - 3 of 4 runs had no frame over 37 ms.
  - Static run 1 had one 371 ms frame at 2807,-797, about 190 m from the middle, 66 s into the session. The other static run didn't. Cause not found: the next step would be a capture of that walk (`-profilestop townenter`).

### D. Far shadow cache redraws while walking (towncross, 100 m at 6 m/s)

- Each run redrew the cache 10 times (every 10 m), each over 4 frames: 40 slice frames of about 1,000.
- Matched per frame, against frames within 15 of a slice that drew none:

  | Variant | Slice frames | Frame ms | Main ms | Render ms | GPU ms |
  |---|---|---|---|---|---|
  | static | 80 | 16.92 vs 16.55 | 10.15 vs 9.93 (+0.2) | 4.33 vs 4.26 | 14.94 vs 13.72 (+1.2) |
  | animated | 80 | 16.42 vs 16.41 | 10.27 vs 9.74 (+0.5) | 4.25 vs 4.27 | 14.19 vs 13.76 (+0.4) |

- A redraw costs about +0.2-0.5 ms main and +0.4-1.2 ms GPU, on 4 frames every 10 m (4% of frames while walking).
- Scrolling the cache instead of redrawing it would save under 1 ms on those frames. Neither variant had a frame over 35 ms while crossing.

- Logs: `results/q56logs`, frames: `results/q56frames`, shots: `results/q56-shots` on the laptop.
- **Public repo:** `Tools/bench/lib.sh` line 3 defaults `P` to a path with a Windows user name in it. It's already on main; it should use `$HOME/Projects/Punchy`.
- Cost: this session so far (jobs 28-29): 232 calls, peak 260k context, $17.0 (usage_log with ~/.claude-pro-2 added).

## 2026-11-07 Job 29 (refactor 3.4): where the lake's GPU time goes (q57.sh)

- **Build:** Profile build of refactor/water-costs a21cb739.
- **Runs:**
  - 1920x1080 set explicitly, render scale 1, `-gfx High`, `-weatherseed 4`, uncapped, a fresh game every run.
  - Order P W S D X X D S W P per spot (2 rounds of each variant).
  - Then once each: shore `-benchnopost` and `-benchnoshadows`, and under `-benchoff Underwater`.
  - 23 sessions, 0 crashes, 0 exceptions. Every run stood at -1624,-488.
- **Spots:** job 25's lake stop at noon.
  - Shore: the player stands in the lake beside the sea-folk pillar, with water over the lower two thirds of the screen.
  - Under (`-benchpitch -35`): the camera is under water looking up, so the water surface's underside fills the whole screen.
- **Switches:** `-benchnoshader Water` turned off 3 materials (Cave water, Water, LandmarkWaterfall). `-benchoff Underwater` disabled the camera's underwater component before the camera dipped, so no fog or tint came on.

### Results (Profile GPU timer; mean of 2 rounds unless marked)

| Spot | Variant | GPU ms | vs plain | Frame median ms | vs plain | Render thread ms |
|---|---|---|---|---|---|---|
| Shore | plain | **28.9** (28.9 / 28.9) | | 27.5 | | 5.55 |
| Shore | water off | 19.05 | **−9.85** | 20.75 | −6.75 | 5.45 |
| Shore | `-waterssr 0` | 26.2 | **−2.7** | 25.6 | −1.9 | 5.6 |
| Shore | `-waterdetail 0` | 26.0 | **−2.9** | 24.85 | −2.65 | 5.45 |
| Shore | both | 23.6 | **−5.3** | 23.05 | −4.45 | 5.55 |
| Shore | no post (1 run) | 28.3 | −0.6 | 27.2 | −0.3 | 5.5 |
| Shore | no shadows (1 run) | 27.7 | −1.2 | 27.1 | −0.4 | 4.7 |
| Under | plain | **38.8** (37.8 / 39.8) | | 39.4 | | 3.85 |
| Under | water off | 29.1 | **−9.7** | 30.9 | −8.5 | 3.65 |
| Under | `-waterssr 0` | 38.55 | −0.25 (noise) | 39.65 | | 3.85 |
| Under | `-waterdetail 0` | 34.6 | **−4.2** | 35.5 | −3.9 | 3.7 |
| Under | both | 35.05 | −3.75 | 35.4 | −4.0 | 3.85 |
| Under | underwater fog/tint off (1 run) | 39.7 | +0.9 (inside plain's spread) | 39.5 | | 4.0 |

- **Water is about a third of the lake's GPU frame:** 9.85 ms from the shore, 9.7 ms under. That is far more than the 0-2 ms at fishing village 1, because here water covers most of the screen (the shore view) or all of it (under).
- **From the shore, the two switches split it about evenly and add up:**
  - The reflection march is 2.7 ms and the fine detail (ripple reads, caustics, glitter) is 2.9 ms; together they are 5.3 ms.
  - The other ~4.5 ms is the rest of the water shader and its draws.
- **Under water, the reflection march costs nothing measurable** (−0.25 ms), and the fine detail is the whole of what the switches save (4.2 ms).
  - The underwater fog and tint cost nothing measurable either.
  - So under water: ~4 ms detail, ~5.5 ms the rest of the water, ~0 reflections, ~0 fog.
- **The main thread is ~14-15 ms in every variant**, so the GPU is what limits this spot. The render thread barely moves (0.1-0.2 ms) with water off.
- **What else fills the frame:**
  - With water off, the shore view is still 19 ms GPU and the underwater view 29 ms. Post is 0.6 ms and shadows 1.2 ms of the shore frame.
  - The rest (opaque terrain, flora, the pillar) isn't split here: the GPU recorders read nothing on D3D11. The underwater 29 ms with no water drawn is high for what is on screen, and is worth a follow-up (`-benchnoshader` on the terrain and flora shaders, or the same view a few metres from the pillar) if the supervisor wants it.
- Shots: `results/q57-shots` (shore-plain, under-plain, under-nofog). Logs: `results/q57logs` on the laptop.
- Cost: this session so far (jobs 28-29, watch-queue.sh): 227 calls, peak 260k context, $16.7. `tools/usage_log.py` reads only `~/.claude/projects`; this laptop session runs from a second Claude config folder (`~/.claude-pro-2`), so the CSV in this commit was made with that folder added (49 rows, $633). Jobs 24-27 had missed it.

## 2026-11-07 Job 27 (refactor 3.2): fire instance buffer A/B (q55.sh, q55b.sh; b/bench-stress 87412ee1 for review)

- **Builds:**
  - A = main 01cb543 (e5c88fb4 game code).
  - B = refactor/fire-budgets 96573009 (fire-instances 03783ca9 plus the Ember Forest near/far hand-off fix).
  - Both are Profile builds.
- **Runs:**
  - 1920x1080 set explicitly, render scale 1, uncapped.
  - A B B A per scene, then each build once with `-benchoff LandmarkEffectSystem`.
  - Then one Profiler capture per build and scene (`-profilestop`), read by SysMs.
  - 16 sessions, 0 crashes, 0 exceptions.
- **Scenes:**
  - Ember Forest burning at night: `-benchplace EmberForest: -benchhour 22 -benchview 120,5`.
  - Job 25's 500-fire scene (`-benchfires 500`) and the same spot without flames (`firesbase`), at noon.
- **New on the runner:**
  - A flame counter: flames handed to FireSystem each frame, read just before LandmarkEffectSystem draws them.
  - `FireSystem.Dropped` where the build has it.
  - `-benchview yaw,pitch` at the place stop.

### Results (means of the A B B A rounds; LandmarkEffectSystem from the captures)

| Scene | Build | Frame median ms | Main ms | GPU ms | LandmarkEffectSystem.Update main ms | Flames a frame | Dropped |
|---|---|---|---|---|---|---|---|
| Ember Forest, night | A main | 15.1 | 12.6 | 10.5 | **4.23** | 3152 | n/a (no counter on main) |
| Ember Forest, night | B branch | 14.1 | 9.85 | 12.1 | **1.54** | 3152 | 0 |
| 500 fires | A main | 16.65 | 10.75 | 15.3 | **1.36** | 500 | n/a |
| 500 fires | B branch | 16.1 | 10.0 | 15.1 | **0.19** | 500 | 0 |
| No flames (firesbase) | A / B | 15.45 / 15.5 | 9.2 / 9.4 | 15.15 / 14.9 | | | |

- **Main thread:** the branch cuts LandmarkEffectSystem by 2.7 ms in the Ember Forest (−64%) and by 1.2 ms with 500 fires (−86%).
  - At the Ember Forest that takes the frame from main-bound (main 12.6 ms against GPU 10.5) to GPU-bound.
  - Frame median: −1.0 ms in the Ember Forest, −0.55 ms with 500 fires.
- **Flame count:** the same in both builds (3152 Ember Forest, 500 benchfires), and B drops none.
- **GPU for the flame passes: not measurable cleanly on this laptop.**
  - With 500 fires, flames add only +0.15 ms (A) and +0.2 ms (B) of GPU over the same spot without them, which is within noise.
  - In the Ember Forest, A reads less GPU than B (10.5 vs 12.1). But A with LandmarkEffectSystem off reads more (12.0) than A with it on, which flames cannot cause.
  - A is main-bound there, and the laptop GPU most likely clocks down while it waits. So the Ember Forest GPU numbers are not comparable between A and B, and I'd not read the +1.6 as a flame cost.
  - The off runs are only a GPU baseline. With LandmarkEffectSystem off nothing clears the flame list, so it sits at the 8192 cap and B counts drops; those flames are never drawn.
- **Draw counts (captures):**

  | Scene | Build | SetPass calls | Instanced draws | Tris |
  |---|---|---|---|---|
  | Ember Forest | A | 136 | 3.7k | 1.27M |
  | Ember Forest | B | 138 | 3.1k | 1.33M |
  | 500 fires | A | 293 | 2.6k | 1.56M |
  | 500 fires | B | 294 | 3.4k | 1.78M |

- **Looks:** the Ember Forest screenshots from A and B look the same by eye at yaw 120, pitch 5 (near and far flames, the same glow). The 500-fire shots also match. This is a by-eye check, not a pixel comparison.
- Logs: `results/q55logs` on the laptop. Shots: `results/q55-shots-a`, `results/q55-shots-b`.

## 2026-11-07 Job 26 (refactor 3.5b): static flora variant A/B on refactor/flora-static 5febffdb (q54.sh; b/bench-stress 7aa25cf0 for review)

- **Build:** Profile build of 5febffdb. The build log says `[flora] static (refactor 3.5): 563 of 1088 variants never move, 694018 LOD0 vertices static vs 1622264 moving`.
- **Runs:**
  - The window is 1920x1080 at render scale 1.333 (1440p pixels).
  - The window size is set explicitly every run, and every shot came out 1920x1080.
  - Uncapped, in order A B B A, where A = static variant and B = `-nostaticflora`.
  - Then one A and one B with `-benchnoshadows`, so the shadow pass = GPU minus GPU without shadows.
  - 12 sessions, 0 crashes, 0 exceptions.
- **Scenes:** the job 25 big settlement, the dense forest (under the OakGrove canopy), and the Tors.
  - The Tors used new route stop `-benchplace Tors`, at 2081,2445. Its first run left it out of `-benchstops`, so it was rerun alone with the same order.

### Results (GPU ms, Profile timer; rounds 1 / 2)

| Scene | Static (A) | Animated (B) | A − B | Shadow pass, static / animated | Main ms A / B |
|---|---|---|---|---|---|
| Big settlement | 24.1 / 24.4 | 24.5 / 24.4 | −0.2 (noise) | 0.4 / 0.6 | 9.2 / 9.1 |
| Dense forest | 16.4 / 16.1 | 16.2 / 16.0 | +0.15 (noise) | 0.8 / 0.7 | 9.7 / 9.7 |
| Tors | 22.2 / 22.2 | 22.3 / 22.3 | −0.1 | 1.8 / 1.6 | 8.9 / 9.1 |

- **The static variant makes no measurable difference** at the settlement or the forest. Their round-to-round spread (0.2-0.3 ms) is bigger than the A−B gap.
  - The Tors shows a steady −0.1 ms, which is about 0.5% of its GPU time.
  - So vertex wind is not what limits these scenes.
- **What the flora in view is** (`-benchflora`, plants vs rocks/kit):

  | Scene | Plants in view | Rocks/kit in view |
  |---|---|---|
  | Big settlement | 4,522 (927k tris) | 1,156 (227k tris) |
  | Forest | 10,932 (2.27M tris) | 1,008 (139k tris) |
  | Tors | 7,152 (1.21M tris) | 894 (321k tris) |

  - Even at the Tors only about 21% of flora tris in view are rocks/kit. So the static variant touches a fifth of the vertices at best, and the wind maths it removes is cheap.
- **Main opaque pass:** cannot be split on this build. The GPU recorders read nothing on D3D11, so only the shadow pass is split, by subtraction.
- **Looks:** I compared only the A screenshots by eye (big settlement, forest, Tors). They look normal. There are no B shots, so this is not a pixel comparison; the player lane's same-scene check stands.
- Logs: `results/q54logs` on the laptop. Shots: `results/q54-shots`, `results/q54t-shots`.

## 2026-11-07 Job 25 (refactor 1.2): stress scenes on e5c88fb4, uncapped (q53.sh; b/bench-stress 472b629d for review)

- **Build:** Profile build of 01cb543, the same game code as job 24.
- **Runs:**
  - The window is 1920x1080, at render scale 1 (1080p) and 1.333 (1440p pixel count; the laptop desktop clamps bigger windows).
  - Order ABBA over 2 rounds.
  - 12 timed sessions plus 5 capture sessions, read by SysMs at scale 1.
  - 0 crashes, 0 exceptions.
- **New runner switches** (on b/bench-stress, for review):
  - `-benchpitch <deg>`: the camera's pitch on arrival. It is needed for the underwater view at render scale, because only the route applies render scale and it resets the pitch to 12.
  - `-benchflora`: reads each flora layer's cull counts back from the GPU and logs instances and tris in view, split into plants and rocks/kit buildings (FloraForm.Bones onward).
- **How to read the numbers:**
  - Frame = median. GPU is the Profile timer. Main and render thread are means from the runner.
  - Draw counts, tris and top 5 come from the scale-1 capture. Draw Calls and Batches are still not recorded, so the table shows SetPass calls and instanced batched draws.

### Results (1080p | 1440p pixels)

| Scene | Frame ms | GPU ms | Main ms | Render thr ms | Worst ms | Bound | SetPass / instanced draws / shadow casters | Tris |
|---|---|---|---|---|---|---|---|---|
| Big settlement (46 buildings of 152 on 6 settlements, at 2972,-885) | 19.1 \| 24.6 | 16.9 \| 24.5 | 9.3 \| 9.2 | 5.5 \| 5.2 | 30 \| 29 | GPU \| GPU | 361 / 10.8k / 556 | 3.1M |
| Dense forest (under the OakGrove canopy, 1740,3355) | 14.6 \| 18.3 | 12.9 \| 16.6 | 9.1 \| 9.8 | 4.5 \| 4.3 | 26 \| 27 | GPU \| GPU | 344 / 8.9k / 239 | 3.5M |
| Fires base (start spot, no flames) | 15.7 \| 24.4 | 14.7 \| 24.3 | 9.6 \| 9.2 | 3.6 \| 3.4 | 41 \| 40 | GPU \| GPU | not captured | |
| 500 fires (same spot, `-benchfires 500`) | 16.9 \| 26.4 | 15.7 \| 25.8 | 11.1 \| 10.6 | 3.8 \| 3.5 | 40 \| 34 | GPU \| GPU | 293 / 3.2k / 219 | 1.7M |
| Lake at noon (-1624,-488, yaw 0) | 25.2 \| 44.8 | 25.1 \| 45.8 | 10.6 \| 11.9 | 4.1 \| 4.2 | 43 \| 66 | GPU \| GPU | 249 / 4.2k / 336 | 2.0M |
| Lake, camera under water (`-benchpitch -35`) | 38.2 \| 66.5 | 37.8 \| 64.3 | 10.9 \| 16.6 | 2.9 \| 3.5 | 50 \| 83 | GPU \| GPU | 151 / 3.0k / 294 | 1.2M |

### Top 5 systems (SysMs, scale 1; ms per frame, all threads / main)

| Scene | Top 5 |
|---|---|
| Big settlement | shadows (URP) 2.62/0.07, creature render 1.93/0.30, creature brain 1.49/0.06, flora 0.84/0.84, colossi 0.38/0.38 |
| Dense forest | creature render 2.57/0.51, creature brain 1.86/0.07, shadows (URP) 1.24/0.07, flora 0.61/0.61, colossi 0.33/0.33 |
| 500 fires | LandmarkEffectSystem.Update (FireSystem.Draw) 1.31 main, creature brain 1.37/0.06, shadows (URP) 1.18/0.08, creature render 1.12/0.34, flora 0.69/0.69 |
| Lake | creature render 1.73/0.28, shadows (URP) 1.60/0.07, creature brain 1.36/0.06, flora 0.72/0.72, fauna director 0.70/0.70 |
| Under water | shadows (URP) 1.35/0.06, creature brain 1.28/0.05, fauna director 1.07/1.07, creature render 0.82/0.25, flora 0.75/0.75 |

### Flora in view (`-benchflora`, end of each stop)

| Scene | Plants in view | Rocks/kit in view | Plant share of in-view flora tris |
|---|---|---|---|
| Dense forest | 10,932 (2.27M tris) | 1,008 (139k tris) | 94% |
| Big settlement | 4,522 (927k tris) | 1,156 (227k tris) | 80% |
| Fires spot | 2,959 (642k tris) | 744 (86k tris) | 88% |
| Lake (the far shore) | 7,936 (1.33M tris) | 1,000 (174k tris) | 88% |
| Under water | 3,861 (539k tris) | 257 (53k tris) | 91% |

- **Shadow lists:** the flora shadow lists read nearly empty (0-121 instances).
  - Most flora shadows are probably drawn from FloraSystem.ShadowCache, which keeps its own counts that this switch does not read.
  - So take the in-view numbers as the main view only.

### Notes

- **Every scene is GPU-bound at both sizes.** The main thread stays at 9-12 ms everywhere, except under water at 1440p (16.6).
- **The lake is the worst scene by a wide margin:**
  - Noon: 25 ms GPU at 1080p, rising to 46 ms at 1440p pixels (+83%).
  - Under water: 38 ms, rising to 64 ms (+70%).
  - Both are pixel-bound, consistent with q43 (water is GPU and fill).
- **Pixel scaling elsewhere:**

  | Scene | GPU from 1080p to 1440p pixels |
  |---|---|
  | Fires spot | +65% |
  | Big settlement | +45% |
  | Dense forest | +29% (vertex-bound, as in q51) |

- **500 fires**, laid in a 4 m grid by `-benchfires 500` (FireSystem.AddFlame every frame):
  - +1.0 ms GPU at 1080p and +1.5 ms at 1440p.
  - +1.5 ms main thread, nearly all of it LandmarkEffectSystem.Update (1.31 ms, which includes the per-frame mesh rebuild that refactor 3.2 removes).
  - The Ember Forest at night is left to job 27, whose branch counts flames.
- **The big settlement has the most URP shadow work:** 556 shadow casters and 2.6 ms of shadow CPU across all threads.
  - The 46 kit buildings are 1,156 rocks/kit instances (227k tris) against 4,522 plants (927k tris) in view.
  - So flora vertex work there is mostly plants. Job 26 will measure the static variant directly.
- **The lake spot puts the player inside a sea-folk pillar standing in the water.** It stays mid-frame at yaw 0 and 180, and the water fills about two-thirds of the screen.
  - Yaw 180 measured the same GPU (24.7 ms in the dry run), so I kept the card's spot.
- **The 1440p lake runs have many slow frames** (215-379 over 33 ms per stop), which follows from their 45-66 ms medians.
- Logs: `results/q53logs` on the laptop. Shots of each stop: `results/q53-dry-*`.

## 2026-11-07 Job 24 (refactor 1.1): population sweep on e5c88fb4, uncapped (q52.sh)

- Build: Profile from main 01cb543. That is e5c88fb4 plus PR #197 only, which touches bench scripts and no game code, so it is the baseline.
- Settings: `-place meadow -time 12 -gfx Low -fpscap 0`, 1920x1080, `-wildcap N`.
  - The population fills for 70 s, then 7 samples of 3 s each, every one with `-perflog`.
  - 2 rounds, the second in reverse order.
  - 24 sessions, 0 exceptions, 0 crashes.
- Profiler captures: one SysMs capture per N (2000 frames) in mode `def`, round 1.
  - The capture adds 1.2-2.4 ms of main thread. So the `def` rows below use round 2 only, and the SysMs numbers are for shares and per-system ms only.
- `creatures` counts every live CreatureState, not just wild creatures. At cap 180 it reads about 265.
  - Cap 2000 levels off at about 1350 live after 70 s.
- Modes:
  - `near` = `-nobrainlod`: every creature thinks every frame.
  - `def` = the default LOD (80 m, every 4th frame beyond it). This already skips about half the creatures at the meadow.
  - `far` = `-brainlod 20,4`: only creatures within 20 m think every frame. This is "mostly far" and needs no new flag.

### Per N (default LOD; mean of 7 x 3 s samples; worst = max over samples)

| N cap | live | frame ms (worst) | main | render thr | GPU | brain wall (worst) | worker spread | brain summed | brain wait | pose median (worst) | posed/frame | advance | audio | trace | mantrap | wake |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 180 | 264 | 12.3 (34) | 11.0 | 2.99 | 7.0 | 0.77 (3) | 1.31x | 3.9 | 0.063 | 1.72 (3) | 27 | 1.0 | 0.19 | 0.12 | 0.03 | 0.03 |
| 500 | 431 | 12.6 (33) | 11.3 | 2.95 | 7.2 | 1.05 (5) | 1.17x | 6.0 | 0.073 | 3.24 (9) | 53 | 1.7 | 0.20 | 0.10 | 0.04 | 0.06 |
| 1000 | 718 | 12.8 (35) | 11.5 | 2.89 | 7.4 | 1.82 (8) | 1.11x | 11.1 | 0.075 | 3.67 (15) | 76 | 3.1 | 0.22 | 0.06 | 0.06 | 0.09 |
| 2000 | 1330 | 13.1 (35) | 12.3 | 2.94 | 7.9 | 2.88 (9) | 1.05x | 18.5 | 0.115 | 7.94 (15) | 161 | 5.0 | 0.27 | 0.29 | 0.09 | 0.14 |

### SysMs per N (def, round-1 captures; ms per frame, all threads / main thread)

| N cap | capture frame ms | creature brain | creature render | fauna director | creature audio | PresentationSystemGroup (main) | SimulationSystemGroup (main) | instanced draws | tris | GC KB/frame (allocs) | total used / gfx / GC heap MB |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 180 | 13.64 | 4.00 / 0.071 | 2.35 / 0.34 | 0.40 | 0.20 | 1.17 | 1.13 | 7.2k | 2.0M | 2.7 (42) | 1293 / 558 / 38 |
| 500 | 13.93 | 7.05 / 0.076 | 3.28 / 0.37 | 0.45 | 0.22 | 1.31 | 1.18 | 10.3k | 2.2M | 4.9 (43) | 1291 / 558 / 34 |
| 1000 | 13.75 | 11.26 / 0.086 | 5.55 / 0.48 | 0.45 | 0.23 | 1.60 | 1.18 | 22.5k | 3.5M | 2.1 (41) | 1296 / 558 / 39 |
| 2000 | 15.34 | 20.83 / 0.129 | 9.58 / 0.67 | 0.59 | 0.34 | 2.99 | 1.45 | 36.9k | 5.6M | 2.5 (51) | 1299 / 558 / 40 |

- SetPass calls stay at 159-166 and shadow casters at about 203 at every N. Draw Calls and Batches counters are still not recorded.
- `-gclog` printed nothing on this build, so the GC numbers come from SysMs. They show no trend with N.
- Native memory: Total Used rises 6 MB from 180 to 2000, and Gfx stays at 558 MB. System Used reads 1.89-2.05 GB with no trend.
- GPU ms for creatures alone: SysMs has no per-system GPU split. The whole-frame GPU rises 7.0 to 7.9 ms (def) and 7.1 to 9.1 ms (near) as tris go from 2.0M to 5.6M. q45 put the creature GPU at about 0.15 ms at 265 creatures.

### Near / default / far split (main ms, brain wall, brain summed over workers, advance ms, brain wait)

| N cap | near (-nobrainlod) | def (80 m) | far (-brainlod 20,4) |
|---|---|---|---|
| 180 | 11.1 / 1.01 / 5.9 / 2.1 / 0.07 | 11.0 / 0.77 / 3.9 / 1.0 / 0.06 | 11.1 / 0.58 / 2.8 / 0.6 / 0.07 |
| 500 | 11.6 / 1.72 / 10.0 / 3.7 / 0.07 | 11.3 / 1.05 / 6.0 / 1.7 / 0.07 | 11.4 / 0.82 / 4.5 / 0.9 / 0.08 |
| 1000 | 11.8 / 2.48 / 15.9 / 5.7 / 0.08 | 11.5 / 1.82 / 11.1 / 3.1 / 0.08 | 11.8 / 1.28 / 7.6 / 1.5 / 0.08 |
| 2000 | 13.6 / 4.36 / 28.7 / 10.0 / **0.85** | 12.3 / 2.88 / 18.5 / 5.0 / 0.12 | 12.3 / 2.18 / 13.7 / 2.6 / 0.11 |

- Thinks per frame at 2000: near 1320, def 656, far 341.
- Pose does not change with the brain LOD: median 7.9-8.4 ms at 2000 in all three modes.

### What the supervisor asked for

- **Main-thread brain prep as a share of the frame:**

  | N cap | brain prep (main) | share of frame |
  |---|---|---|
  | 180 | 0.071 ms | 0.5% |
  | 500 | 0.076 ms | 0.5% |
  | 1000 | 0.086 ms | 0.6% |
  | 2000 | 0.129 ms | 0.8% |

  - Brain prep here is SysMs CreatureBrainSystem + BrainJob on the main thread: snapshot arrays, lookup and grid build.
  - The snapshot copy itself is a scheduled CopyJob. Its 0.000 ms on the main thread is real: CopyTicks only times the Sync and fallback paths, so the job's own time is not measured.
  - `brain wait` stays at 0.06-0.12 ms, except at 2000 near, where it reaches 0.85 ms. That is the first point where the brain job lands on the main thread's critical path.
- **Growth from cap 180 to 2000 (live 264 to 1330, x5.0):**

  | Cost | 180 → 2000 | Growth | Thread |
  |---|---|---|---|
  | Brain, summed over workers | 4.0 → 20.8 ms | x5.2 | Workers. Wall 0.77 → 2.88 ms (x3.7) |
  | Pose job median | 1.72 → 7.94 ms | x4.6 | Workers. Worst 15 ms |
  | Creature render | 2.35 → 9.58 ms | x4.1 | All threads |
  | Creature render, main thread | 0.34 → 0.67 ms | x2.0 | Main |
  | Readers (audio + trace + mantrap + wake) | 0.37 → 0.79 ms | x2.1 | Main |
  | Brain prep | 0.07 → 0.13 ms | x1.8 | Main |
  | Snapshot | ≈ 0 | — | Main |

  - Brain grows linearly with thinks, at about 14 µs of worker time per creature-think.
  - Pose grows with creatures posed per frame (27 → 161).
  - Trace is noisy (0.06-0.47 ms between samples).
  - Brain prep and the snapshot are the cheapest items.
- **On the main thread:**
  - The frame grows 1.3 ms (def) to 2.5 ms (near) from 180 to 2000.
  - The largest main-thread grower is PresentationSystemGroup, +1.8 ms in the captures. It holds creature render's main part (+0.33) and the pose/render job waits.
  - Next come the readers (+0.4), fauna director (+0.19) and brain prep (+0.06).
- **Bound:** CPU-bound (main thread) at every N. Main is 11-13.6 ms against GPU 7-9 ms.
  - The creature pipeline is a small part of that main thread: the meadow frame's main thread is mostly other systems (colossi 1.0, flora 0.6, weather, caves).
- **Suggested order (from the numbers only):**
  1. Pose and render (2.3-2.5): grows almost as fast as brain, and is the part that reaches the main thread.
  2. Brain worker time: the largest absolute number, but off the main thread until about 1300 near.
  3. Readers.
  4. Brain prep and snapshot: under 1% of the frame at every N.
- Logs: `results/q52logs` on the laptop (not pushed). Script: `lanes/profiler/scripts/q52.sh`.

## 2026-11-07 refactor 1.2: stress stops on v0.13.0 (4fea789), uncapped (b/bench-stress dd1d4738 for review; q51.sh, q51b.sh)

- DONE: new runner stops, used only when named in `-benchstops`:
  - `bigtown`: the settlement with the most buildings.
  - `firesbase` / `fires`: the same spot without and with `-benchfires N` flames (default 500).
  - Also measured: `forest`, `lake`, and an under-canopy spot (`-benchspot 1740,3355,180`; `forest` only looks at OakGrove from a meadow).
  - `lib.sh` run() takes BENCHW/BENCHH for the window size.
- Builds: Bench and Profile, 2 rounds each in reversed order. 0 crashes, 0 exceptions.
- Gotcha: the laptop's logical desktop is 1920x1080, so 2560x1440 windows silently stayed at 1080p (checked with a screenshot). q51's "2560" rows are extra 1080p rounds. The 1440p pixel count was measured as 1080p at render scale 1.333 (post and UI excepted, q51b, Profile, A B B A).

Means. Frame and GPU ms are from Profile builds (Bench under-reads GPU). Main thread ms is from the 4 Bench sessions.
| Stop | GPU 1080p | GPU 1440p pixels | Main thread (Bench) | Render thread | avg fps 1080p (Bench) |
|---|---|---|---|---|---|
| lake | 10.6 | 17.9 (+69%) | 8.6 | 2.2 | 72.9 |
| forest (edge) | 13.7 | 19.8 (+45%) | 8.2 | 2.7 | 67.9 |
| spot (under canopy) | 14.4 | 17.4 (+21%) | 15.1 | 7.7 | 56.5 |
| bigtown (46 buildings) | 17.3 | 25.3 (+46%) | 8.6 | 5.0 | 56.7 |
| firesbase | 14.8 | 24.6 | 9.1 | 3.4 | 61.8 |
| fires (500) | 16.1 | 25.4 | 14.1 | 5.1 | 52.6 |

- CPU or GPU bound:
  - At 1080p on the GTX 1060 Max-Q, every calm stop is GPU-bound: GPU 10.6-17.3 ms vs main thread 8-9 ms.
  - At 1440p pixels the GPU rises 45-69%, so it is pixel-bound. The exception is under the canopy (+21%): flora there is vertex/draw bound, matching q44.
  - `fires` and `spot` are the CPU-limited cases: main thread at or above the GPU frame.
- Fires:
  - 500 flames add about 5 ms main thread and 1.7 ms render thread on Bench (9.1 -> 14.1 / 3.4 -> 5.1). GPU adds only about 1.3 ms at 1080p.
  - The cost is the per-frame mesh rebuild and upload, as roadmap 3.2 expects.
  - Spread is wide: avg fps per session 47-58, and the first check run measured only +1.2 ms main thread. Treat 5 ms as an upper-middle figure.
- bigtown:
  - The biggest settlement on v3 has **46 buildings** (152 across all 6 settlements), so the roadmap's "100 kit buildings" scene doesn't exist.
  - It is the heaviest GPU stop at 1080p (17.3 ms), with render thread 5.0 ms.
  - A 100-building case needs a test layout (world lane) or a different island.
- spot:
  - Main thread 15 ms, render thread 7.7 ms, and many slow frames (up to 114 in a session; 1% low 20-33 fps).
  - Confound: it runs right after a 3.8 km jump from `fires`, with a 10 s settle, so streaming may be in it. The `forest` stop next to it (arriving at boot) is clean.
  - Next: run it first in its own session with a capture.
- lake: water fills about half the screen. It is the most pixel-bound stop (+69%), which matches q43 (water GPU 2.1 ms).
- Shots of each stop: results/q51-dry/*.png on the laptop (not committed).
- NOT DONE:
  - True 1440p: needs a bigger desktop or an exclusive-fullscreen run, and fullscreen on this machine is Zach's call.
  - Draw-call counts: none on these builds.
  - The 100-building settlement.
- NEXT:
  - The canopy spot in its own session with a Profile capture.
  - Phase 1.1 population sweep, once the animal lane has a spawn-count flag.
- Cost: not logged (usage_log run after this entry).

## 2026-11-07 job 23: shared scripts end on their own and touch only their own processes (b/fix-proc-cleanup 9ef5867e, for review)

- DONE: `run-playmode-tests.sh` runs Unity under `timeout 3600` and reports a timeout.
- DONE: `smoke.sh` runs the game under `timeout 400` and closes it by its own PID, found from its log path. It no longer uses `Stop-Process -Name Punchy`.
- DONE: `strays()` moved to `Tools/bench/strays.ps1` with a `-Tree` argument. It kills batch Unity and bench games of this tree, and bee_backend whose parent is gone or being killed.
- DONE: `mpsmoke` stops the client loop as soon as the host run ends. This differs from the card's `timeout 1000` wrapper because that would still leave `wait` hanging for up to 1000 s.
- Checks, using decoy processes in fake trees (old vs new):
  - `strays`, other tree's bench game and batch editor: old killed both, new keeps both.
  - `strays`, this tree's bench game and batch editor: new kills both.
  - `strays`, user's game and interactive editor: both versions keep them.
  - `strays`, bee_backend: new kills a true orphan and the child of a killed editor, and keeps the child of the other tree's editor. Old kept every bee_backend while the decoy interactive editor was alive, so this is not a like-for-like comparison.
  - `mpsmoke` with the host ending before its world is up: old still waiting at 25 s (loop allows 900 s), new returned after 8 s (stubbed 2 s host runs, 2 rounds).
  - `run-playmode-tests.sh` with a fake editor and the limit lowered to 3 s: stopped, printed "Timed out", exit 1.
  - `smoke.sh` on a real Bench build (2049f8c), 3 caps, keyboard and mouse driving stubbed out, decoy Punchy.exe running: 0 exceptions, 0 games left, decoy survived.
- NOT tested: a real hung Unity editor, a real two-game `mpsmoke`, or `smoke.sh` with live input. bee_backend with a process between it and Unity would not be caught until that process exits.
- Found, not fixed: `Tools/bench/drive.ps1` picks its target with `Get-Process Punchy | Select-Object -First 1` and sends real keystrokes and focus changes. With another Punchy.exe running it can drive the wrong game. Fix suggestion: pass a PID.
- Numbers: this is script hygiene, so there are no frame-time numbers (the perf-fix before/after rule doesn't apply).
- Learned: Git Bash `( exe & )` keeps a stub bash as the exe's parent, so it does not make an orphan in tests. Use `Start-Process`.
- NEXT: refactor Phase 1.2 stress scenes.

## 2026-11-06 q50e: after Zach's reboot (13:29) the capped 0.5 s present waits are gone

- Bench build of 2049f8c, run stop, back to back (q50e.sh): **capped at 60, 3 of 3 sessions clean** (avg 59.0-59.2 fps, worst 29.7-34.3 ms, no hitch over 100 ms); uncapped 2 of 2 clean (avg 119-120 fps, worst 22-32 ms). Before the reboot the same build stalled 494-533 ms in 6 of 6 capped sessions.
- So it was machine state on this laptop since about 08:00-09:45 that a restart cleared (Zach found nothing unusual on screen). Not code. Cause still unknown; if 0.5 s DXGI.WaitOnSwapChain frames come back in capped runs, try an uncapped run and a restart before bisecting.
- Profile captures also clean after the reboot: q50.sh on 2049f8c, run + salt x3 capped at 60: **0 frames over 100 ms in 6 captures** (before: 20 waits in 6).
- q49's four waits were this too; no player-side action unless it is seen on another machine.
- Cost: 8 calls, peak 60k context, $0.4

## 2026-11-06 q50: the 0.5 s present waits come from the 60 fps frame cap on this laptop since this morning, not from any code change

**Short answer:**
- **The animal editor is not on this laptop.** The only Unity process here is a 14 MB windowless console unity.exe, running since Nov 1. Memory is fine too: 22 of 32 GB free, paged pool 1 GB, so the paged-pool leak isn't here either. The "editor closed" comparison can't be done here, so I bisected instead.
- **The trigger is `-fpscap 60`** (FrameRateCap: vSyncCount 0, Application.targetFrameRate 60). Same Bench build of 2049f8c, run stop, back to back:
  - **capped at 60: 6 of 6 sessions have 1-3 frames of 494-533 ms**, Profile and Bench builds alike, with or without a capture;
  - **uncapped: 0 of 3** (worst 14-16 ms).
- **It is not code.** The 781fa5a Profile build made at 06:27 was clean in q46 (06:36) and once at 10:16. At 11:05 the same build had 8 waits in 6 captures. A fresh 781fa5a build, a ba97b20 build, a 2049f8c build and a 2049f8c build with the bench probe's boot removed all show them. The bench probe is cleared as well.
- **It started on this laptop between about 07:00 and 09:45 today.** Capped Profile captures were clean before that (q40; q46 06:36; q47 07:00, 4 sessions). From q49 at 09:45 on, nearly every capped capture had them.
- **Every one has the same shape:** main sits 474-498 ms in DXGI.WaitOnSwapChain (WaitForLastPresentation), the render thread idles, and game code is normal. A present that isn't retired for about 0.5 s looks like a display or compositor stall: this is an Optimus laptop (GTX 1060 Max-Q renders, Intel HD 630 drives a 3840-wide 60 Hz display).
  - Uncapped, the game never waits on the frame-latency object, so it doesn't see it.
  - The keep-awake helper holds ES_DISPLAY_REQUIRED, and the System log shows no display or GPU driver events today.
- **What changed at about 08:00-09:45 is unknown.** It's environment, not code. A display setup change (an external 4K monitor, resolution or scaling) is my first guess, and only Zach can say.
- **Effects:**
  1. **Profiler-lane method:** my Profile captures use -fpscap 60 (so 2000 frames cover a stop). Until this is cleared they'll carry false 0.5 s frames. I'll treat any 0.5 s DXGI.WaitOnSwapChain frame in a capped run as this, and capture uncapped where possible.
  2. **q49's 4 waits** were this too, not #175. q49's Bench results (uncapped) stand.
  3. **Possible player issue:** a player with the 60 cap on a laptop in the same state would see it. Worth one check on the main PC (cap 60, an Optimus or iGPU display) before calling it laptop-only.

**Method:**
- run and salt walk-up captures (q50.sh) on:
  - 2049f8c: 3 x 2, 20 waits;
  - ba97b20: 2 x 2, 5;
  - 2049f8c with no probe boot: 2 x 2, 6;
  - a fresh 781fa5a build: 1, crashed on quit (known, fixed in #175);
  - the old 781fa5a build: 3 x 2, 8.
- No-capture checks, run stop: q50c.sh (Profile + Bench at -fpscap 60) and q50d.sh (Bench uncapped).
- Logs: results/q50logs.
- Cost: 22 calls, peak 290k context, $2.6

## 2026-11-06 q49: q46 rerun in full on main 2049f8c (quit-crash fix PR #175): no crash, hitches gone; four 0.5 s present waits in Profile captures

**Short answer:**
- **No crash** in 9 quits: 2 route sessions, 4 join/leave processes and 3 Profile runs all closed cleanly. The SurfaceGlow quit crash did not return. It was 1 in about 10 quits in q46, so 9 clean quits is encouraging, not proof.
- **Hitches are gone on this main:**

  | | job 28 | q40 | q46 (781fa5a) | **q49 (2049f8c)** |
  |---|---|---|---|---|
  | join/leave host: frames over 33 ms | 2 | 60 | 3 / 2 | **0 / 0** |
  | join/leave host: 1% low fps | 55.5 | 31.1 | 63.1 / 54.3 | **63.0 / 51.6** |
  | join/leave client: frames over 33 ms | 0 | 26 | 0 / 0 | **0 / 0** |
  | townwalk: worst ms (1% low fps) | 26.2 | 331 | 418 / 29.8 | **25.1 (65.0) / 22.6 (69.1)** |
  | run: frames over 33 ms (avg fps) | 3 (100) | 24 (88) | 0 / 0 (121 / 118) | **0 / 0 (130.5 / 128.5)** |
  | glide: frames over 33 ms (avg fps) | 64 (59) | 23 (77) | 0 / 1 (98 / 87) | **0 / 2 (102 / 74)** |

  - The townwalk's saguaro skin frame (q48, A-82 row 4, not merged yet) fell outside the measured window in both sessions, as in q48. It isn't fixed yet; it just wasn't counted.
- **FaunaDirector is out of the spike frames** in all 3 Profile captures.
  - Its inclusive mean is 0.39-0.50 ms against a median of 0.07, because of its time-sliced Comfort steps, which top out at 4-7 ms (q40: 10-28 ms spikes).
  - The Comfort slices still reach 4-5 ms on some frames. If the frame budget gets tight, a smaller slice would help.
- **New: four frames of 0.5 s, all in Profile captures, all the main thread waiting on the GPU present:**
  - run: 509 and 520 ms, 8 s apart; salt walk-up: 502 and 521 ms, 25 s apart; fishing village: none.
  - In each one, main spends **474-498 ms in DXGI.WaitOnSwapChain** (inside WaitForLastPresentation). The rest of the frame is normal script and ECS work (under 10 ms each). The render thread is idle (Semaphore.WaitForSignal).
  - **So the GPU, or the driver's present, took about 0.5 s; the game's CPU code didn't.**
  - None in the 4 Bench sessions (no frame over 44 ms in run or glide). None in q40's or q47's Profile captures on older mains.
  - **First suspect: the animal lane's Unity editor**, open on this laptop for this run (the supervisor's note). It shares the one GPU, and an editor repaint, shader compile or bake can hold it for that long. W-114, W-115 and W-116 in #175 are the other new factor.
  - To tell them apart: rerun the run + salt captures with the editor closed. If the waits stay, it's in #175. About 25 minutes whenever the editor is shut.

**Method:**
- q46.sh retargeted (q49.sh): Bench + Profile builds of 2049f8c, each started only with 6 GB or more free (21 GB was free both times).
- Bench, uncapped, frames over 33 ms: v2 townwalk, run, glide, and the host + client join/leave at the v2 cave, 2 sessions each.
- Profile captures (-fpscap 60, last 2000 frames) of run, the v2 fishing village and the salt walk-up, through BigFrame (call trees of the 0.5 s frames) and BProfileTools.
- Logs: results/q49logs.
- Cost: 10 calls, peak 275k context, $1.2

## 2026-11-06 q48: Millfield big frame traced (most likely) to the WalkingSaguaro colossus skinning on the main thread, main 781fa5a

**Short answer:**
- **Every session has one 459-465 ms frame in MonoBehaviour Update** (Update.ScriptRunBehaviourUpdate 436-441 ms). It comes **right after "ColossusRig: saguaro skinned (178950 verts...)"** in all 4 probe sessions.
  - That's the WalkingSaguaro colossus (2925,-1710) building its skin weights in managed loops over 179k vertices: Fauna/ColossusRigs.cs, the saguaro builder, about lines 200-290.
  - It runs **once, when the camera first comes in range**, which on the v2 townwalk happens near its start in east Millfield.
- **That fits the Millfield frame:**
  1. Same size (331 / 418 ms then, 460 now).
  2. It runs once per session, and the saguaro line sits just before the hitch in both hit sessions (q40, q46 route 1).
  3. The "skinned" line appears in every session, including the ones without a logged hitch (q46 route 2, q47, q48).
- **Why it looked Bench-only and random:** the skin lands within a second or two of the townwalk stop starting. The runner only logs hitches in the measured window, so whether it was counted depended on that timing. In q48's 8 sessions it always fell just before the window: the runner's worst was 23-27 ms while the probe saw 460 ms. The q47 Profile runs were the same (skin line present, stop clean). **It is not release-only; the earlier tallies were timing luck.**
- **SurfaceGlow's far scan is cleared:**
  - 11 landings a session, none lined up with a slow frame in the walk.
  - Upload is 2 x 160x160 RGBA32F = 800 KB per landing.
  - The scan itself runs 460-790 ms but on a worker. The 780 ms first scan is during load.
- **Not proven:** the probe times player loop phases, not single scripts. The saguaro is the only thing logged in that frame and the timing matches every session, but a profiler capture of that exact frame would settle it. A Profile run with -profilestop on herewarm (where the skin lands) can do that if wanted.
- **Suggested fix (animal lane, ColossusRigs.cs):** move the skin build off the main thread (Burst job, or spread over frames), or bake it ahead. The tortoise and mesa tortoise rigs use the same pattern ("tortoise skinned", "mesa tortoise skinned"), so they probably hitch the same way when first approached.

**Also seen at load (expected, for the record):**
- The 12 s island bake frame: InitializationSystemGroup 9.6 s plus MonoBehaviour Update 1.9 s.
- Then 1.4 s, 0.8 s and 0.35 s frames in PresentationSystemGroup (first creature and flora uploads) before "world ready".

**Method:**
- New runner switch `-benchprobe [ms]` (branch b/bench-probe, one commit on main, Tools/bench only; for review). It times every second-level player loop system with a stopwatch, works in release builds, and on any frame over the threshold logs:
  - the 8 slowest systems;
  - GC gen0 collections;
  - SurfaceGlow far-scan state.

  It also logs each far-scan landing with its texture upload size.
- The first probe build never hooked the frame start (the first top-level loop phase has no sub-systems in Unity 6). That's fixed. Those 4 sessions (q48logs) are only a count: no runner hitch over 100 ms.
- Bench build of 781fa5a with the probe, v2 townwalk, uncapped, 4 sessions.
- Script: q48.sh. Logs: results/q48blogs.
- Cost: 14 calls, peak 265k context, $1.5

## 2026-11-06 Millfield townwalk big frame: not reproduced in the Profile build, main 781fa5a

**Short answer:**
- **4 Profile sessions of the v2 townwalk, none over 36 ms** (worst 33.4-35.8 ms). So there is no capture of the big frame.
- Over all runs so far, the frame shows **only in the Bench (release) build**: 2 of 3 Bench sessions (q40 331 ms, q46 418 ms), 0 of 5 Profile sessions (q40's townwalk capture plus these 4).
- **Both hits were at exactly the same spot: (3253,10,-857), on the east side of Millfield.** The route times differed (89.3 s and 59.9 s), so the trigger is the camera position, not time.
- **The log shows nothing loading at that moment.** Around the 418 ms frame there are only FolkChat lines and routine [farshadow] timings. No [stream] batch, bake, dungeon or rig line.
- It fits **something that runs once when the camera crosses a threshold near there and finishes faster in the Profile build's timing, or overlaps a background job differently.**
  - One candidate is position based: SurfaceGlow's far map, the same system as the quit crash. It rescans when the camera has moved MoveBeforeFarRescan from the last scan, and uploads two textures on the main thread when the scan lands.
  - That's a guess, not shown.
- **Quit crash:** not seen in these 4 Profile runs (q46 hit it once).

**Next options (your call):**
1. **Bench timing probe:** a few more Bench sessions with the runner logging, on any frame over 200 ms, which known per-frame systems ran long. The bench runner can read the game's own stopwatch fields (CaveSystem's slow-frame marks, SurfaceGlow.FarScanMs, the stream batch timings) without a profiler. That's runner-only tooling, my lane.
2. Ask the world lane what sits or streams in at (3253,-857) on v2 (east Millfield).
3. Park it: it's once per walk, at one spot, and only in release timing.

**Method:** Profile build of 781fa5a, v2 route stop townwalk alone, uncapped, the last 2000 frames of each stop captured. The route log's worst frame covers the whole stop. BigFrame listed frames over 100 ms (none). Script: q47.sh. Logs: results/q47logs.
- Cost: 6 calls, peak 250k context, $0.6

## 2026-11-06 FaunaDirector recheck after PR #172 (time-sliced comfort refresh), main 781fa5a: fixed; plus a shutdown crash

**Short answer:**
- **PR #172 fixed the FaunaDirector hitches.** Join/leave and running are back to job 28 levels or better:

  | | job 28 (6f139d0) | q40 (adb11e0) | now (781fa5a, 2 sessions) |
  |---|---|---|---|
  | join/leave host: frames over 33 ms | 2 | 60 | **3 / 2** |
  | join/leave host: 1% low fps | 55.5 | 31.1 | **63.1 / 54.3** |
  | join/leave host: worst ms | 34.9 | 43.3 | 33.6 / 33.4 |
  | join/leave client: frames over 33 ms | 0 | 26 | **0 / 0** (1% low 81-82 fps) |
  | run: frames over 33 ms | 3 | 24 | **0 / 0** |
  | run: avg fps / 1% low / worst ms | 100.1 / 36.5 / 34.7 | 88.4 / 22.2 / 76.3 | **121.0 / 54.0 / 25.4** and 118.1 / 56.7 / 29.7 |
  | glide: frames over 33 ms | 64 | 23 | **0 / 1** (avg 97.5 / 86.6 fps) |

- **The townwalk big frame is real and tied to a place.** Session 1 had a **418 ms** frame at exactly the same spot as q40's 331 ms one: Millfield, (3253,10,-857), on the v2 townwalk. Session 2 didn't hit it, at 29.8 ms worst, so it doesn't happen every time. Something there loads or builds once, probably a building, interior or door near that point. That is the next thing to capture. **World lane, once captured.**
- **CRASH, stopped per the crash rule.** It came in the first Profile run (the run stop) **after the stop had finished ("BenchRoute: done")**, so during quit. It's a native crash in a Burst job:

  ```
  TerrainSource.PondDig            (Terrain/TerrainSource.cs:417)
  TerrainSource.SampleHeight       (Terrain/TerrainSource.cs:674)
  FloraPlacement.Place             (Flora/FloraPlacement.cs:1690)
  SurfaceGlow.FarScanJob.Execute   (IJob, worker thread)
  ```

  - Line 417 reads the biome blob (`ref var biome = ref set.Biomes[core.Ids[i]]`). So the likely cause is SurfaceGlow's far scan job (W-101 row 1, 43747a5d) still running at quit after the TerrainSource blobs were freed.
  - SurfaceGlow.Release() completes the job, but only when Release runs. If the terrain's blobs are disposed first, the job reads freed memory.
  - **First time seen** in any bench log on this laptop (q27-q46). It's a shutdown crash, so players would see a crash on quit, not mid-game.
  - Suggested owner: world lane (SurfaceGlow / terrain teardown order). The fix: complete the far job before the terrain blobs are disposed, or have the job's owner dispose them.
- **Not run because of the stop:** the 3 Profile captures (run, v2 fishing village, salt walk-up) that would have confirmed FaunaDirector is gone from the spike frames. The Bench numbers above already show the hitches gone. I can rerun the captures when you say.

**Method:**
- Bench build of 781fa5a (#172 + #173), uncapped, frames over 33 ms logged.
- The v2 route stops townwalk, run and glide; the host + client join/leave at the v2 cave (210 animals). 2 sessions each.
- Script: q46.sh. Logs, including the crash log prof46-run.log: results/q46logs.
- Cost: 12 calls, peak 240k context, $1.1

## 2026-11-06 creature render breakdown at the v3 forest spot, main adb11e0

**Short answer:**
- **Creature rendering is cheap on the GPU here: about 0.15 ms** (Profile build: 6.35 -> 6.2 ms with creatures off). q41's 0.85 ms came from the Bench build's GPU timer, which the water test (q43) already showed is unreliable. With shadows off the creature share is about 0.05 ms; at a quarter of the pixels, about 0.25 ms. All three are within noise of each other.
- **CPU: 0.80 ms per frame across threads, 0.22 ms of it on main.**
  - The game's pass log puts the main-thread part at 0.21 ms: extras 0.07, cull 0.04, anchors 0.04, upload + draw 0.03.
  - The rest (about 0.6 ms) is the Burst pose job on workers.
  - Creatures off saves about 0.3 ms of frame (main 9.7 -> 9.4 and 8.2 -> 8.0; about 3 fps).
- **Counts:** about 90 creatures loaded; 29-38 kept after the behind and frustum cull; 1,100-1,450 body segments drawn (1,190-1,660 with extras).
- **Draws:** 4 instanced draws (near, mid and far bands, plus a no-shadow band for colonies and traces), each submitted in every pass that takes them.
  - The counters show **7,078 instances and 1.17 M triangles a frame from creatures** (instanced draws 7,108 vs 30 and triangles 2.21 M vs 1.04 M, plain vs creatures off).
  - That's about 5 draws of every segment: the depth prepass, the main pass, and **all 3 shadow cascades**.
- **Far creatures do not draw at full detail.** There are three detail bands by distance:
  - near, under 40 m: 336 triangles a segment;
  - mid, 40-100 m: 112;
  - far, over 100 m: 48.
- **What far creatures still do:**
  1. **No distance cutoff**: any creature in front of the camera is drawn, however far.
  2. **Every band casts shadows**, including far creatures well past the 50 m shadow distance. Each band is one instanced draw with 2 km bounds, so Unity can't cull single instances out of cascades. Every segment goes into every cascade. That's where the about 5 draws a segment come from.
- **Optional small fix (animal lane, CreatureRenderSystem.Passes.cs, not a free file):** draw the far band with ShadowCastingMode.Off, the way colonies already are. Past 100 m it is beyond the 50 m shadow distance anyway. This removes up to 3 of every far segment's 5 draws.
  - At today's cost (0.15 ms GPU) it isn't worth a card on its own. It matters if creature counts or segment counts grow, so it fits the roadmap's bigger crowds.
- **Not over 0.5 ms on the GPU.** The q41 flag for creature render stands only for CPU (0.8 ms, mostly worker pose time).

**Method:**
- Profile build adb11e0p2, v3, 150 m east of the CinderSnail (2349,-2575), uncapped, 20 s.
- Creatures off (-benchnocreatures: neither posed nor drawn) against plain, alone, with camera shadows off, and at render scale 0.5.
- 2 rounds, order reversed; -renderpasslog on every run. Round 1 plain and creatures off were captured through SysMs, which costs a few fps in round 1.
- Band triangle counts are from FaunaDirector.BuildCapsule(12,6,4 / 8,3,2 / 6,2,1); band distances are PoseNear 40 and PoseFar 100.
- Script: q45.sh. Logs: results/q45logs.

| variant | GPU ms with creatures (r1 / r2) | GPU ms creatures off (r1 / r2) | creature share |
|---|---|---|---|
| plain | 6.4 / 6.3 | 6.3 / 6.1 | 0.15 |
| camera shadows off | 6.3 / 6.3 | 6.3 / 6.2 | 0.05 |
| render scale 0.5 | 5.1 / 5.1 | 4.8 / 4.9 | 0.25 |

| counter (per frame) | plain | creatures off |
|---|---|---|
| instanced draws | 7,108 | 30 |
| triangles | 2.21 M | 1.04 M |
| shadow casters | 109 | 100 |
| SetPass | 436 | 420 |

- Cost: 10 calls, peak 225k context, $1.0

## 2026-11-06 flora breakdown at the v3 cave approach: passes, and vertex vs pixel bound, main adb11e0

**Short answer:**
- **Flora costs 2.4 ms GPU here** (8.1 -> 5.7 ms with flora shaders off; q41 saw 2.0 in the Bench build).
  - **About 1.0 ms is the shadow casters.** Shadows cost 1.2 ms with flora and 0.2 ms without. Flora is 307 of the 334 shadow casters.
  - **About 1.4 ms is the depth prepass plus the main pass.** The PC renderer is Forward+ with **depth priming forced**, so flora is drawn in three passes: depth prepass, main (depth-equal) and shadows.
- **With depth priming on, flora is vertex/draw bound, not pixel bound.** At a quarter of the pixels (render scale 0.5), flora still costs 2.65 ms (6.7 vs 4.05), while the rest of the scene drops from 5.7 to 4.05 ms.
- **Depth priming is what keeps flora's pixel cost down.** With priming off, the GPU frame goes to **22.0 ms** (39 fps) with flora and 6.8 ms without, so flora's cost becomes about 15 ms. Its fragment shading has heavy overdraw (alpha-tested leaves), which priming culls to one shaded pixel. **Don't turn priming off.**
- **Triangles: the counter doesn't see flora.** It reads 4.45 M with flora and 4.27 M without, because FloraSystem draws through Graphics.RenderMeshIndirect and indirect draws aren't counted. Instanced draws (9.6k / 10.5k) and SetPass (231 / 224) barely change. Flora's real vertex count would need FloraSystem's own instance x mesh counts. The render-scale result already says it's vertex/draw bound.
- **Where to cut (world lane):**
  1. **Flora vertex work, all passes:** fewer vertices per instance at distance (mesh LODs or impostors past some range). Every vertex is processed 3 times (prepass, main, up to 3 shadow cascades).
  2. **Shadow casters:** about 1 ms. Cut by limiting flora to the near cascades, or by a cheaper shadow mesh. The cheap far caster (PR #158) already helps; this spot still pays 1 ms.
  3. **Main pass:** with priming the main pass shades only visible pixels. Splitting prepass from main would need a GPU-pass timer this D3D11 build doesn't give.
- **No self-fix:** flora is in the world lane's files. The runner gained two switches for this job (bench tooling only), pushed as b/bench-noprime-scale (one commit on main) for review:
  - `-benchnoprime`: depth priming off on every URP renderer.
  - `-benchrenderscale <x>`: URP render scale.

**Method:**
- Profile build of adb11e0 with the new switches, v3 route stop caveapproach (a walk from 400 m to 100 m from the biggest cave), uncapped.
- Each pass was switched off with and without flora (-benchnoshader Flora). 2 rounds, order reversed; tables give the mean.
- Round 1 plain and flora-off were also captured through SysMs for the render counters. Round 1 plain read 8.4 ms GPU with the capture running, against 7.8 uncaptured.
- Script: q44.sh. Logs: results/q44logs.

| variant | fps | median ms | GPU ms (with flora) | GPU ms (flora off) | flora's share |
|---|---|---|---|---|---|
| plain | 85.4 | 11.4 | 8.1 | 5.7 | **2.4** |
| camera shadows off | 92.6 | 10.7 | 6.9 | 5.5 | 1.4 (so shadows hold 1.0) |
| depth priming off | 39.5 | 25.2 | **22.0** | 6.8 | **15.2** |
| render scale 0.5 | 103.5 | 9.4 | 6.7 | 4.05 | 2.65 |

- Round-to-round GPU spread: 0.2 ms or less, except plain (8.4 captured vs 7.8).

| counter (per frame) | with flora | flora off |
|---|---|---|
| triangles (indirect draws not counted) | 4.45 M | 4.27 M |
| instanced draws | 9572 | 10511 |
| SetPass | 231 | 224 |
| shadow casters | 334 | 27 |

- Cost: 9 calls, peak 210k context, $0.9

## 2026-11-06 finding 11 follow-up 2: where the village water's frame time goes, main adb11e0

**Short answer:**
- **Water is real render work, not an idle wait.** In the Profile captures at v3 fishing village 1, water costs:
  - **GPU 2.1 ms** (7.05 -> 4.85 ms with water shaders off). The Bench build's GPU timer showed only 0.3 ms for the same switch, so that timer under-reads it. Trust the frame and fps drop (1.5 ms, 101 -> 117 fps) over the Bench GPU figure.
  - **About 1.4 ms of render jobs on worker threads** (EngineJob inclusive 5.10 -> 3.68 ms), spread over:
    - RenderLoop.DrawSRPBatcher (inclusive 1.39 -> 0.75);
    - SRPBatcher.Flush (0.88 -> 0.46);
    - RenderLoop.Sort (0.85 -> 0.51);
    - SRPBatcher.DrawCommandsInjection (0.89 -> 0.72).
  - **0.6 ms on the render thread** (3.1 -> 2.5; DrawBuffersBatchMode 1.00 -> 0.68).
  - **0.15 ms of DXGI.WaitOnSwapChain on main** (0 with water off): the CPU waiting for the GPU to present. That's the visible tip of the GPU cost. In the Bench build, where the main thread is shorter, it becomes the 1.5 ms gap between frame and main thread.
- **The extra sort and SRP-batcher flush time** suggests water is drawn as many separate transparent objects (sorted back to front, each breaking a batch), not as one or a few draws. That's a guess from the markers. A water renderer and draw count would confirm it.
- **Suggested card, world lane:**
  1. Count the water draws at the village.
  2. If it's many tiles or chunks, merge them, or draw them as one batched (instanced, or in the opaque-after-opaques queue) set.
  3. Check the water shader's per-pixel cost (2 ms GPU for a coastline is a lot on this laptop).
- The opaque/depth copies were already ruled out (q42).

**Method:**
- Profile build of adb11e0, v3 fishing village 1 (-2151,3731), uncapped, 20 s fully captured.
- Plain vs -benchnoshader Water, 2 rounds each (A B B A). Every capture went through BProfileTools.Analyze. The diff is the mean of the 2 plain runs minus the mean of the 2 water-off runs, per marker.
- The Profile build is main-thread bound (10.6 ms), so its frame moves only 0.35 ms (10.9 -> 10.5 mean). The work and GPU deltas are the useful part.
- Script: q43.sh. Analyses: results/q43logs.

| run | fps | median ms | GPU ms | main ms | render thread ms |
|---|---|---|---|---|---|
| plain 1 / 2 | 91.7 / 91.6 | 10.5 / 10.5 | 7.0 / 7.1 | 10.7 / 10.7 | 3.1 / 3.1 |
| water off 1 / 2 | 94.5 / 95.9 | 10.2 / 10.1 | 4.9 / 4.8 | 10.6 / 10.4 | 2.5 / 2.5 |

- Cost: 6 calls, peak 200k context, $0.5

## 2026-11-06 finding 11 follow-ups: village water and GC.Alloc callers, main adb11e0

**Short answer:**
- **The opaque/depth copies are not the water cost.** At v3 fishing village 1, copies off changes nothing (101 fps, 9.8 ms). Water off gives 116.7 fps, 8.3 ms, and copies off on top adds nothing.
- With water off the frame falls 1.5 ms, but GPU only 0.3 ms (5.3 -> 5.0), the render thread 0.5 ms (2.7 -> 2.2), and the main thread not at all (8.5).
  - With water on, the frame (9.8 ms) is longer than the main thread (8.5 ms). With water off they match (8.3 / 8.4).
  - So water adds a wait the timers don't attribute: likely a GPU or present sync rather than work.
  - Next step: Profile captures, plain vs water off, comparing the main-thread wait markers. About 20 minutes; I can run it.
- **GC: two callers make about 60% of the 10-12 KB a frame, at all three spots:**
  - **IMGUI (GUIUtility.BeginGUI): 3.3 KB, 36 allocations a frame.** Unity's OnGUI pass allocates every frame while any MonoBehaviour has an OnGUI, even one that draws nothing. 11 game scripts have OnGUI, among them Items, Doors, Interiors, FolkTalkSystem, InteractionInputSystem, TempleSockets, FrameRateCap, NetMenu, MainMenu and DebugControls (and the bench runner in bench builds).
  - **Items.Update: 3.1-3.4 KB, 30-35 allocations a frame.** It runs about 12 steps a frame (chests, net serve/receive, target search, quests, tests, inventory keys, draw). The capture can't say which one allocates. The deep-profiling run that would have shown it timed out (see below).
- Smaller, all under 1.5 KB a frame:
  - FaunaDirector.Update 0.8-1.4 KB (10-19 allocations; most at the village).
  - FloraSystem.LateUpdate 0.2-0.9 KB (0.9 at the cave approach).
  - AmbientParticleSystem 0.7 KB (cave approach only, 1.7 allocations, so a few big ones).
  - WeatherSystem 0.35-0.67 KB, CaveSystem 0.3-0.45 KB, FolkTalkSystem about 0.3 KB, CreatureBurrowSystem 0.3 KB.
  - InteractionPrompt.OnGUI 0.2 KB, LandmarkEffectSystem 0.2 KB.
- **No self-fix:** Items.cs and the OnGUI scripts are other lanes' files and busy. The fix for both is clear enough for a card:
  1. Items: find and cache the per-frame allocation.
  2. OnGUI: disable the component, or set useGUILayout = false, when a script has nothing to draw. Every frame they all pay the IMGUI layout pass.

**Water test:** Bench build, v3 fishing village 1 (-2151,3731), uncapped, 20 s, 3 rounds, order rotated. Means of 3:

| variant | fps | median ms | GPU ms | main ms | render thread ms |
|---|---|---|---|---|---|
| plain | 100.6 | 9.8 | 5.4 | 8.5 | 2.7 |
| copies off (-benchnocopies) | 100.8 | 9.8 | 5.3 | 8.5 | 2.7 |
| water off | 116.7 | 8.3 | 5.0 | 8.4 | 2.2 |
| water + copies off | 116.2 | 8.4 | 5.0 | 8.4 | 2.2 |

- Spread across rounds: 1.2 fps or less, so this is solid.

**GC callers, bytes / allocations per frame (Profile build, whole stop captured; parent = the nearest profiler sample above each GC.Alloc):**

| caller | forest | village | cave approach |
|---|---|---|---|
| IMGUI GUIUtility.BeginGUI | 3310 / 36 | 3310 / 36 | 3310 / 36 |
| Items.Update | 3144 / 30 | 3442 / 35 | 3182 / 31 |
| FaunaDirector.Update | 793 / 10 | 1447 / 19 | 787 / 10 |
| WeatherSystem.Update | 352 / 5 | 672 / 9 | 352 / 5 |
| FloraSystem.LateUpdate | 203 / 7 | 204 / 7 | 919 / 8 |
| AmbientParticleSystem.Update | - | - | 738 / 1.7 |
| CaveSystem.Update | 304 / 4 | 304 / 4 | 446 / 5 |
| FolkTalkSystem (ECS) | 343 / 9 | 280 / 7 | 283 / 7 |
| CreatureBurrowSystem (ECS) | 293 / 4 | 293 / 4 | 293 / 4 |
| LandmarkEffectSystem.Update | 212 / 4 | 213 / 4 | about 228 / 4 |
| InteractionPrompt.OnGUI | 204 / 6 | 204 / 6 | 235 / 6 |
| **total** | **9.7 KB / 132** | **10.8 KB / 146** | **12.1 KB / 139** |

- **Deep profiling didn't work here.** The BuildDeep build with -deepprofiling never reached its stop in 900 s (load is too slow under deep profiling), so there are no exact call sites. A dedicated attempt would need a much longer timeout, or deep profiling switched on only for the stop.
- Script: q42.sh. Tool: GcCallers.cs.txt (lanes/profiler/scripts). Logs: results/q42logs.
- Cost: 17 calls, peak 191k context, $1.2

## 2026-11-06 audit finding 11: v3 per-system sweep (ms per system, GC, draw counters), main adb11e0

**Short answer (flags over 0.5 ms):**
- **Flora is the biggest single cost.**
  - Cave approach: GPU 2.0 ms (fps 86 -> 114 with flora shaders off), CPU 1.24 ms (FloraSystem.LateUpdate 0.78 ms on main).
  - Forest: GPU 1.15 ms, CPU 0.50 ms.
  - Village: GPU 0.45 ms, CPU 0.56 ms.
- **Creature brain: 0.8-1.7 ms** of job time per frame (1.7 at the fishing village). Almost all of it is on workers (main thread 0.05 ms), so it costs frame time only when the workers are full.
- **Creature render: 0.8-1.5 ms CPU** (0.26-0.42 ms of that on main), plus GPU 0.85 ms in the forest, 0.4 at the village and 0.25 at the cave.
- **URP shadows: 0.8-1.7 ms CPU**, on the render thread and workers. GPU 0.3 ms (forest), 0.5 (village), 1.35 (cave approach).
- **Colossi: 0.54 ms at the cave approach**, mostly ColossusWalker.Update at 0.43 ms on main (a walker near the biggest cave). It's 0.28 ms 150 m from the CinderSnail and 0.15 at the village. Colossus GPU is 0 within noise everywhere.
- **Water at the fishing village: frame 9.8 -> 8.3 ms (100 -> 117 fps) with water shaders off**, but measured GPU drops only 0.4 ms and the main thread doesn't move. Something about water costs about 1.5 ms that the GPU timer doesn't show (the opaque/depth copies are the first suspect; not tested). Water is 0 at the other two spots, and water's CPU is 0.015 ms. **World lane.**
- **Under 0.5 ms everywhere:**
  - Ambient life 0.15-0.32 ms (AmbientParticleSystem; GPU about 0.1).
  - Critters 0.04-0.11 ms.
  - Far shadows 0.02 ms CPU (land frame 0.07 ms; GPU inside the colossus figure, 0).
  - FaunaDirector 0.18-0.27 ms on average (but see the 1-2 s spikes in the q40 entry).
  - Creature audio 0.1-0.18 ms. Landmarks 0.05 ms.
- **GC: 10-13 KB and 132-151 allocations every frame**, at all three spots. That's about 1 MB/s at 100 fps (1-9 collections per stop). Not flagged by ms, but steady per-frame allocation is worth finding. SysMs doesn't attribute it yet.
- **Draw calls:** "Draw Calls Count" and "Batches Count" aren't recorded on this D3D11 build. What is recorded, per frame:

  | spot | SetPass | instanced draws | shadow casters | triangles |
  |---|---|---|---|---|
  | forest | 438 | 6.3-7.3k | 109 | 2.2-2.4 M |
  | village | 139 | 5.2-6.6k | 262 | 2.4-2.8 M |
  | cave approach | 230 | 8.8-9.6k | 334 | 4.1-4.3 M |

- **Frame:** forest 118 fps, village 101 fps, cave approach 86 fps (Bench build). All three are main-thread or present bound except the cave approach, where flora's GPU cost shows. No frames over 50 ms in 42 Bench runs and 6 Profile runs.

**Method:**
- v3 island, uncapped, main adb11e0. Spots:
  - Forest: 150 m east of the Ember Forest CinderSnail (2349,-2575).
  - Village: v3 fishing village 1 (-2151,3731).
  - Cave approach: the route stop caveapproach, a walk from 400 m to 100 m from the biggest cave.
- **CPU:** Profile build, the whole stop captured, 2 rounds. Each capture went through a new editor tool, SysMs.cs.txt (lanes/profiler/scripts). A system's ms is the inclusive time of its outermost samples per frame, summed over all threads; the main-thread share is shown separately. GC is the GC.Alloc samples. Counters are averaged over every frame.
- **GPU:** Bench build. Each system's shaders were switched off in turn (water; flora; creatures; colossus + far shadow; particles, ambient and critters; camera shadows), and its cost is that run's gpu ms against a plain run. 2 rounds, order reversed. The tables use the mean of both rounds; round-to-round GPU spread was 0.1-0.2 ms.
- **Limits:** AmbientLife and FarShadow aren't profiler markers, so their CPU cost sits inside their callers. Creature brain includes BrainJob, which runs on workers.
- Script: q41.sh. Logs and SysMs outputs: results/q41logs.

**CPU, ms per frame (all threads / main), mean of 2 captures:**

| system | forest | village | cave approach |
|---|---|---|---|
| flora | 0.50 / 0.50 | 0.56 / 0.56 | **1.24 / 0.78** |
| creature render | **0.78** / 0.26 | **0.99** / 0.31 | **1.45** / 0.42 |
| creature brain | **0.78** / 0.05 | **1.74** / 0.05 | **1.55** / 0.05 |
| URP shadows | **0.77** / 0.07 | **1.53** / 0.08 | **1.69** / 0.07 |
| colossi | 0.28 | 0.15 | **0.54** |
| ambient life | 0.25 | 0.15 | 0.32 / 0.27 |
| fauna director | 0.18 | 0.26 | 0.25 |
| ground detail | 0.10 | 0.09 | 0.32 / 0.12 |
| creature audio | 0.09 | 0.17 | 0.12 |
| critters | 0.04 | 0.05 | 0.11 |
| landmarks | 0.05 | 0.05 | 0.05 |
| far shadows | 0.02 | 0.02 | 0.02 |
| water / rivers | 0.02 | 0.01 | 0.01 |
| GC per frame | 10.2 KB, 136 allocs | 11.2 KB, 147 | 12.4 KB, 147 |

- Other main-thread scripts at 0.1-0.4 ms on every spot: WeatherSystem.Update 0.25-0.35, CaveSystem.Update 0.17-0.41, Items.Update 0.19, Mantrap.Update 0.16. Mantrap ticks every plant each frame, even far from any; that's small and not flagged.
- The ECS groups (SimulationSystemGroup 1.1-1.3 ms, PresentationSystemGroup 0.8-1.2 ms) contain the creature render and brain scheduling above.

**GPU, ms saved with the system's shaders off (plain gpu: forest 6.2, village 5.35, cave approach 7.5):**

| switched off | forest | village | cave approach |
|---|---|---|---|
| flora | **1.15** | 0.45 | **2.0** |
| creatures | **0.85** | 0.4 | 0.25 |
| camera shadows | 0.3 | 0.5 | **1.35** |
| water | 0.3 | 0.4 (**frame -1.5 ms**) | 0 |
| colossus + far shadow | 0 | 0 | 0 |
| particles / ambient / critters | 0.1 | 0.1 | 0 |

**Follow-ups I'd suggest (not done; measure-only job):**
1. Village water: rerun with -benchnocopies to see whether the opaque/depth copies are the hidden 1.5 ms. Profiler lane, can run next.
2. Per-frame GC: attribute the 140 allocations a frame to callers (BigFrame-style call stacks on GC.Alloc). Profiler lane.
3. ColossusWalker 0.43 ms near the cave: check which walker and why. Animal lane.

- Cost (both 11-06 sweeps, q40 + q41): 48 calls, peak 161k context, $4.0

## 2026-11-06 idle sweep (Zach): frames over 33 ms on main adb11e0

**Short answer:**
- **No frames of 0.5 s or more, no hangs, no crashes, no exceptions** across the v2 route, 6 village spots, the salt colossus walk-up and a host + client join/leave.
- **One 331 ms frame**: v2 townwalk in Millfield (3253,-857), 89 s into the route. It wasn't repeated in the townwalk capture (worst 37 ms), and the log shows nothing around it. Cause unknown; I'll watch for a repeat.
- **FaunaDirector.Update is in the slow frames of all 4 captures**: 10-28 ms on those frames against 0.25-0.35 ms normally. It looks periodic, every 1-2 s (fishing village: 1.0, 2.0, 15.1, 17.1 s; salt walk-up: 28.2, 30.2, 32.2 s). This is the biggest main-thread spike in the sweep. **Animal lane** (FaunaDirector is too big and busy for a self-fix).
- **Join/leave got worse than job 28** (main 6f139d0): the host now logs 60 frames over 33 ms (was 2), worst 43 ms, 1% low 31 fps (was 56). The client logs 26 (was 0). They come about once a second, which fits the FaunaDirector tick (224 animals at the cave).
- **Fast movement:**
  - Run: 24 frames of 36-76 ms (job 28: 3); worst 76 ms (was 35), 1% low 22 fps (was 37).
  - Glide: better than job 28: 23 frames of 34-65 ms (was 64), avg 77 fps (was 59).
  - Glide slow frames: BuildChunkMeshJob 45 ms on a worker (normally 13), FloraSystem PlaceJob 11 ms, SurfaceGlow ScanJob 8 ms, FaunaDirector 10 ms. Streaming while moving fast is still the open item.
- **Villages are fine:** v3 fishing villages 1-4 at 92-106 fps with 0-3 frames over 33 ms (worst 40 ms). v2 fishing village 73 fps, desert village 112 fps, salt walk-up 114 fps.

**Method:** q28's sweep, retargeted (q40.sh). Bench build, uncapped, frames over 33 ms logged:
- the v2 route stops;
- every v2/v3 fishing village and the v2 desert village, 30 s each;
- the v3 salt crystal colossus walk-up;
- a host + client join/leave at the v2 cave.

Then Profile captures (60 fps cap so 2000 frames cover the stop) of townwalk, glide, the v2 fishing village and the salt walk-up, through BigFrame and BProfileTools. The fish wharf run was dropped because -place prop: is broken (#137). Logs: results/q40logs.

| stop | avg fps | 1% low | median ms | worst ms | frames over 33 ms (job 28) |
|---|---|---|---|---|---|
| town | 100.0 | 53.1 | 9.9 | 21.9 | 0 |
| townwalk | 96.4 | 28.0 | 10.0 | 331.1 | 6 (0) |
| forest | 91.6 | 36.4 | 10.7 | 37.0 | 1 (0) |
| cave | 171.0 | 44.3 | 5.5 | 30.5 | 0 |
| lake | 92.6 | 32.5 | 10.6 | 33.5 | 1 (0) |
| river | 89.8 | 36.7 | 11.0 | 31.0 | 0 |
| run | 88.4 | 22.2 | 9.8 | 76.3 | 24 (3) |
| glide | 77.0 | 22.8 | 11.6 | 65.3 | 23 (64) |
| dash | 89.0 | 40.6 | 11.1 | 29.9 | 0 (1) |
| join/leave host | 114.1 | 31.1 | 8.5 | 43.3 | 60 (2) |
| join/leave client | 123.7 | 32.3 | 7.6 | 39.3 | 26 (0) |

- Colossus placements on v3 this build: 12, including the new CinderSnail at (2199,-2575).
- Cost: included in the audit finding 11 entry above.

## 2026-11-05 job 34: new shadow defaults (PR #158) vs the old default, main c19e799

**Short answer:**
- The new default (cheap far caster + cached far shadows, near 25 m) cuts the **shadow passes' GPU cost by about half where flora shadows matter**:
  - Fishing village: 3.5 -> 1.5 ms, GPU 12.1 -> 10.1 ms, +7.6 fps (67.1 -> 74.8).
  - Swamp spot: 4.3 -> 2.2 ms, GPU 12.5 -> 10.4 ms, +5.3 fps (68.7 -> 74.0).
- **Forest and desert village: no real difference** (0.2 ms or less). Shadows there cost about 1 ms either way.
- **CPU shadow cost is unchanged**: the render thread's Shadows.Draw is the same in new and old at every spot. The saving is all GPU.
- **Hitches: none over 300 ms** in 24 Profile runs and 2 sweep sessions. Worst frame 62 ms (swamp, old, round 1).
- **Stall check: 0 frames of 0.5 s, 0 hangs**, both sweep sessions finished. That makes 6 clean BenchTune sessions since PR #159.

**Method:**
- Profile build of main c19e799, v2 island, uncapped (-fpscap 0), hitch log at 300 ms. 20 s measured at each stop (forest: the route stop).
- Variants: new (no flags), old (`-cheapfarcaster 0 -cachedfarshadows 0`), and no camera shadows (`-benchnoshadows`). Shadow-pass GPU = variant - no shadows.
- 2 rounds, order reversed in round 2. Tables give the mean of both. Round 1 new and old were also captured for the CPU markers.
- Then a Bench build of c19e799, 2 BenchTune sweep sessions at the swamp spot.
- **Spot note:** job 33's "fv1" (-3304,-1644) is now a swamp forest on v2. The only fishing village on v2 is at -2883,-2121, so both are reported. Desert village: the Sonoran HumanVillage at 3045,-827.
- Script: q38.sh. Logs: results/q38logs.

| spot | variant | fps | median ms | GPU ms | shadow-pass GPU ms |
|---|---|---|---|---|---|
| fishing village | new | 74.8 | 13.1 | 10.1 | 1.5 |
| | old | 67.1 | 14.6 | 12.1 | 3.5 |
| | no shadows | 78.5 | 12.5 | 8.6 | - |
| swamp (job 33 "fv1") | new | 74.0 | 13.3 | 10.4 | 2.2 |
| | old | 68.7 | 14.4 | 12.5 | 4.3 |
| | no shadows | 81.4 | 11.9 | 8.2 | - |
| forest | new | 90.8 | 10.8 | 6.6 | 0.9 |
| | old | 88.3 | 11.4 | 6.8 | 1.1 |
| | no shadows | 96.9 | 10.1 | 5.7 | - |
| desert village | new | 101.9 | 9.7 | 7.5 | 0.8 |
| | old | 102.0 | 9.8 | 7.6 | 0.9 |
| | no shadows | 112.0 | 8.9 | 6.7 | - |

- Round-to-round spread: GPU within 0.6 ms (swamp new 10.1 / 10.7, forest new 6.9 / 6.3). The fishing and swamp new-vs-old gaps (2.0-2.1 ms) are well outside that.
- Fishing and swamp are still GPU-light compared with the frame (main thread about 9-11 ms, frame 13 ms), so frame time falls by about 1.1-1.5 ms, not the full GPU saving.

**CPU shadow markers (round 1 captures, ms per frame, mean):**

| spot | Render Shadows.Draw new / old | Workers Shadows.Draw new / old | MainLightShadow new / old |
|---|---|---|---|
| fishing | 0.59 / 0.59 | 0.40 / 0.40 | 0.65 / 0.65 |
| swamp | 0.62 / 0.61 | 0.41 / 0.41 | 0.68 / 0.67 |
| forest | 0.82 / 0.80 | 0.51 / 0.51 | 0.89 / 0.87 |
| desert | 1.37 / 1.33 | 0.75 / 0.76 | 1.46 / 1.42 |

- The desert village has the highest CPU shadow cost (1.4 ms render thread, buildings) but the lowest GPU shadow cost.

**Sweep (Bench build, swamp spot, GPU ms, session 1 / 2):**

| set | GPU ms |
|---|---|
| new (default) | 12.29 / 12.24 |
| old (cheap=0, cached=0) | 13.58 / 13.71 |
| Option 1: x0.5, 2 cascades | 12.21 / 12.16 |
| No flora shadows | 11.79 / 11.92 |
| Cheap only | 12.65 / 12.79 |
| Cached only | 13.37 / 13.69 |
| New + still | 12.86 / 12.94 |

- In-session, new beats old by 1.4 ms and is within 0.4 ms of no flora shadows. Cheap does most of the work; cached adds about 0.4 ms on top.
- Still far shadows still cost about +0.6 ms over the new default. Keep them off.
- The sweep's absolute GPU is about 2 ms higher than the Profile runs at the same spot (a different build and a longer stop). Compare within the table, not across.
- 0.5 s frames: 0 and 0. Hangs: 0. Hitches over 300 ms: none.

- Cost: 29 calls, peak 303k context (session), $2.5

## 2026-11-05 b/fix-stall-hang: the 0.5 s frames and hangs came from the bench runner, not the game

**Short answer:**
- The recurring 510-523 ms frames and the 3 hangs (q33, q34, q35) happened **only in sessions using BenchTune**, the live shadow panel added for job 33.
- BenchTune, its sweep and the route each called `FrameTimingManager.CaptureFrameTimings()`, so during a sweep it ran **up to 3 times a frame**.
- With one capture per frame (b/fix-stall-hang, Tools/bench/BenchmarkRoute.cs.txt only), the same sweep on the same game commit had **no 0.5 s frames and no hangs in 4 sessions**. Worst frame 125 ms.
- The game itself is not implicated, and no dump was needed. Fix for review: branch b/fix-stall-hang (one commit on main a35a4d0).

**Evidence:**
- Earlier bench logs without BenchTune: q27, q28, q29 and q31, 137 logs, 688 hitches over 50 ms, **0** in the 500-529 ms band.
- With BenchTune before the fix:
  - q34 + q35 (sweep): 8 sessions, 8 frames of 508-523 ms (one of 663), 1 permanent hang and 1 452 s freeze.
  - q33 (BenchTune without a sweep): 2 runs that never finished their stop.
- A Profile build with the same sweep (q36, 2 sessions, every frame captured) showed no frame over 300 ms. The stall needs the release build's timing; I didn't chase why.
- After the fix (q37 = q35's sweep, Bench build of b19e37d with the fixed runner): fv1 x2 and forest x2, 0 frames of 0.5 s, 0 hangs. Every session ended normally ("BenchRoute: done").
- **Not proven:** hangs were 3 in about 24 BenchTune sessions, so 4 clean sessions is good but not conclusive. Later sweeps will keep counting.
- Scripts: q36.sh (Profile capture), q37.sh (after). dump.ps1 is ready (dbghelp MiniDumpWriteDump, exact PID, Punchy only, output stays in results/) for a repeat. It was not used.
- Cost: 17 calls, peak 285k context (session), $1.4

## 2026-11-05 job 33 re-run: the shadow sweep after W-107 PR #156 (card holes, cached far shadows), main b19e37d

**Short answer:**
- At fishing village 1, **cheap + cached comes within 0.5 ms of no flora shadows** (11.8 vs 11.3 ms; default 13.3). Adding still changes nothing.
- In the forest, every option is within about 0.5 ms of default (9.3-10.2 ms), so flora shadows barely matter there.
- **Looks:** the cheap far caster's holes fixed the solid blob; its forest shadow is now dappled like default. Cheap + cached gives a broader, flatter patch.
- **Near range 15 m with the cache loses most of the forest's ground shadow** (see the sheet). There's a gap between 15 m and where the cached shadow starts.
- **Still far shadows still cost +0.3 ms** (13.6 vs 13.3 fv1, 10.2 vs 9.9 forest) and save nothing. The world agent says the cost is the per-vertex fade.
- **Recommendation:** cheap + cached at the default 25 m near range. Drop still unless its fade is made cheaper.

**Method:** as job 33 (q34): Bench build, v2, uncapped, BenchTune in-session sweep, 4 s settle + 8 s measured per set, 2 sessions per spot (the second in reverse order). Tables give the mean of both sessions. Script: q35.sh. Sheets: shots/job33/rerun-fv1.jpg (session 2), rerun-forest.jpg (session 1). Logs: results/q35logs.

| setting | fv1 gpu ms (s1 / s2) | forest gpu ms (s1 / s2) |
|---|---|---|
| default | 13.26 (13.15 / 13.36) | 9.93 |
| Option 1: x0.5, 2 cascades | 12.01 | 9.38 |
| No flora shadows | 11.32 | 9.34 |
| Cheap far (with holes) | 12.00 | 9.75 |
| Still far | 13.60 | 10.16 |
| Cached far | 12.65 (12.93 / 12.37) | 9.90 |
| Cheap + still | 12.07 | 9.93 |
| Cheap + cached | 11.83 (12.16 / 11.50) | 9.86 |
| All three | 11.82 (12.23 / 11.41) | 9.88 |
| All three, near 15 m | 11.77 (12.14 / 11.40) | 9.75 |

- The fv1 combinations differ by about 0.8 ms between sessions (order and drift), so the ranking among cheap+cached, all three and all-n15 is within noise. The gap to default (about 1.4 ms) is not.

**Stall repeat (investigation, b/fix-stall-hang):**
- q35 fv1 session 1 **hung for good**: the sweep finished, the log stopped at 13:06:11 (187 s into the stop; the 10 s status line stops too), and the run was killed at the 900 s timeout. This is the third hang in three sweeps (q33 twice, q34 once for 452 s).
- **Signature:** sessions with a hang or near-hang have recurring hitches of **510-523 ms** (q35 fv1-1: 521 @ 52 s, 523 @ 94 s, 510 @ 188 s right before the hang; fv1-2: 521, 510; q34: 514, 508, 520, 663).
  - A wait with a 0.5 s timeout firing repeatedly, then once never returning.
  - The earlier "500 ms stalls" on this laptop were blamed on a firewall dialog. The dialog check is clean now.
- No crash, no exception, nothing in the Windows System log. The Player.log just stops.
- Next step, if you want the slot: a Profile build at fv1 with `-profilestop here` and the hitch log at 400 ms. The 0.5 s frames will then be in the capture, showing what they wait on.
  - A frozen process can't write its last frame, so for the hang itself a dump is the only way. I'd ask Zach before using a dump tool.

- Cost: 14 calls, peak 285k context (session), $1.0

## 2026-11-05 job 33 (Zach): shadow options 1 and 2 vs W-107's far-tree switches, with screenshots

**Short answer:**
- On main a38f9ca (W-102 + W-107), flora shadows cost only **about 1.6 ms of GPU at fishing village 1 and 0.6 ms in the forest**. That's default against no flora shadows. W-102 already took the big share.
- **The cheap far caster gets 70-100% of that back:** cheap + still with a 15 m near range = the no-flora-shadows number.
  - **But its look is wrong in the forest:** the far caster throws a large, solid, dark blob where the default casts a dappled canopy shadow (see the forest sheet).
- **Still far shadows on their own cost more than default** at fishing village 1 (+0.6 ms, 13.7 vs 13.1 ms). They're neutral in the forest.
- Option 1 at x0.5 / 2 cascades saves about 0.9 ms (fv1) and 0.5 ms (forest), and shortens every shadow.
- The High preset (x1.5, 4 cascades) costs +1.1 ms (fv1) and +0.8 ms (forest).

**Method:**
- Bench build of a38f9ca, v2, uncapped, 1280x720.
- The bench runner's new BenchTune sweep (`-benchtunesweep`) runs every setting in one session, so the light, weather and camera match: 4 s settle, 8 s measured, screenshot.
- 2 sessions per spot, the second in reverse order. Shown: forest mean of both; fv1 from session 1, because session 2 froze (see notes).
- GPU ms from FrameTimingManager.
- Default here is the bench profile's Shadows 1.0: 50 m, 3 cascades; trees cast to 60 m and shrubs to 40 m (W-102), both capped by the 50 m shadow distance.
- Scripts: lanes/profiler/scripts/q33.sh (separate sessions, numbers only) and q34.sh (sweep). Sheets: shots/job33/sheet-fv1.jpg, sheet-forest.jpg. Logs and full shots: results/q33logs, q34logs, q34shots.

| setting | fv1 gpu ms (fps) | forest gpu ms (fps) | look |
|---|---|---|---|
| default (x1 = 50 m, 3 cascades, W-102 cast 60/40 m) | 13.07 (74) | 9.89 (97) | — |
| High preset: x1.5, 4 cascades | 14.20 (67) | 10.66 (87) | Same as default in these views. |
| Option 1: x0.75, 3 cascades | 12.68 (77) | 9.79 (99) | Close to default; shadows end at 38 m. |
| Option 1: x0.5, 2 cascades | 12.14 (74) | 9.42 (102) | Shadows end at 25 m; far trees unshaded. |
| Option 2: trees 30 m, shrubs 20 m | 12.61 (77) | 9.63 (100) | The forest shadow stops short of the tree line. |
| No flora shadows | 11.50 (83) | 9.30 (104) | Flat: fv1 is visibly brighter under the canopy. |
| Cheap far caster | 11.95 (81) | 9.58 (101) | **Forest: a big solid shadow blob, darker and larger than the canopy's dappled shadow.** |
| Still far shadows | 13.69 (71) | 9.90 (98) | Like default. **Slower** at fv1. |
| Cheap + still | 11.80 (81) | 9.56 (101) | As cheap. |
| Cheap + still, near 15 m | 11.47 (84) | 9.51 (101) | As cheap; the solid blob comes closer. |
| Cheap + still + option 1 x0.75 | 11.60 (83) | 9.50 (101) | As cheap. |

**For the world lane (W-107):**
1. **Cheap far caster's shape is too solid.** It draws a filled silhouette where the real tree has gaps, so far shadows get darker and blockier than near ones, and the seam at the near range is visible.
   - Suggestion: give the card or mesh alpha-tested holes from a canopy noise texture, or a lower shadow strength for the far caster.
2. **Still far shadows cost +0.6 ms at fv1.** Possibly the still path adds draws rather than replacing them. Worth checking that the still and near lists don't overlap.
3. Cached far shadows (row 3) aren't in yet. They'd remove the remaining far-caster cost.

**Notes:**
- **Two freezes, cause unknown:**
  - q34 fv1 session 2 froze for 452 s in one frame, during the "cheapstill" set. The process was alive before and after, and the system log has no sleep or display-driver event.
  - Two q33 sessions (fv1 x0.5/4 cascades, forest trees 30 m) never finished their stop in 15 min while the game kept running.
  - None of the three is tied to one setting. I'll watch for it; if it repeats I'll capture it.
- fv1 (v2 -3304,-1644) is a misty swamp forest by the village. The mist still drifts between sets, so judge fv1 looks loosely; the forest sheet is the clean comparison.
- Live use: launch the bench build (a38f9ca) with `-benchtune` (add `-island v2` etc.). The BenchTune panel shows fps, GPU and main ms. F9 hides it, F10 picks a row, F11 changes it, F12 saves a screenshot named by the settings. Rows: shadow distance, cascades, tree/shrub cast distance, flora shadows, cheap far caster, still far shadows, cached far shadows (pending), near range, still-from distance.
- Cost: 42 calls, peak 285k context (session), $5.1

## 2026-11-05 job 32: #102 island-ready frame breakdown, and the W-102 flora-shadow baseline (read only, main 7492c31)

### A) #102: the island-ready frame

**Short answer: the frame is the island bake running on the main thread.**
- The frame is 12.0 s on v2 and 14.3 s on v3. It's the same within 1% over 3 runs each, and the weather seed changes nothing.
- IslandV2System.OnUpdate is 10.4 s (v2) / 12.7 s (v3) of it. Burst jobs are only 0.5-1 s of that; the rest is managed code with no markers.
- The bake already times itself in its log (`[bake] stages ms`, `[bake] v3 generate ms`, `[island] baked in`). Those lines rank it without a deep profile.
- **Biggest wins:**
  1. Bat folk placement: 2.3 s on v2.
  2. Rivers: 2.0-2.5 s.
  3. v3 generating the whole v2 island first and throwing part of it away: 1.9 s.
  4. V3 ranges: 2.2 s.
- None of this is in profiler-owned files, so there's no self-fix. All of it belongs to the **world lane** (terrain/island/caves).

**Method:**
- Profile build, launched with `-profiler-enable` capturing from the first frame, `-fpscap 20`, `-benchstops here`.
- 3 runs each on v2 and v3. The island seed is fixed in code (`IslandV2.PickRealms`, base seed 202), so the runs vary `-weatherseed` 1-3.
- BigFrame call tree of the longest frame, plus the bake's own stopwatch lines in each run's log.
- One deep-profiling build (`-deepprofiling`). It hit the 900 s timeout inside `PickRealms` after a 4 GB capture, so its timings are distorted by deep-profiling overhead. It only showed that the unmarked time is managed noise math (`Warped -> Fbm -> Value -> H01 -> H -> Scramble`).
- Scripts: lanes/profiler/scripts/q32.sh. Logs: results/q32logs/.

**The frame (median of 3 runs, ms):**

| | v2 | v3 |
|---|---|---|
| Island-ready frame | 12 000 | 14 300 |
| IslandV2System (all) | 10 440 | 12 730 |
| of which Burst job waits (RiverBaking SampleCells about 490, RoadBaking Ground 230-400, others under 30 each) | about 900 | about 1 100 |
| `[island] baked in`: generate | 1 815 | 4 540 |
| `[island] baked in`: places (TerrainAuthoring.BuildPlaces + falls + archipelago) | 8 580 | 8 150 |
| BehaviourUpdate in the same frame (WeatherSystem about 200, CaveSystem about 160, the rest under 80 each) | about 1 090 | about 1 100 |
| Other frames: launch frame 0 / frame 1 / frame after ready | 7 200 / 1 100 / 500 | 7 200 / 1 090 / 440 |

**Ranked bake stages (ms, 3 runs: v2 range; v3 range):**

| # | stage | v2 | v3 | where | likely cause | suggested fix | lane |
|---|---|---|---|---|---|---|---|
| 1 | batfolk | 2 332-2 345 | 1 014-1 016 | `Terrain/Caves/BatFolkBaking.cs:110` (Build), called at `TerrainAuthoring.cs:229` | Managed main-thread placement. Attempt loops at :244 (huts, 60 tries) and :287 (props, 80 tries) probe the cave SDF. `Ceiling` (:326) marches up to 200 `source.CaveDistance` calls per probe. `OnPath` (:349) scans every cave segment per test. | Make the probes Burst. Put `Ceiling`/`CaveDistance` in a Burst function, or run each site's placement as a Burst job (sites are independent, so IJobParallelFor over sites). Also index segments by chamber node rather than scanning all of them. | world |
| 2 | rivers | 2 019-2 124 | 2 532-2 543 | `TerrainAuthoring.cs:159-160`: `RiverBaking.Build` twice (jittered + plain; W-76 already shares the drainage grid) | About 0.5 s is the Burst SampleCellsJob. The rest is managed tracing and smoothing, done twice. | Run the two river bakes in parallel or as jobs. Check whether the jittered map can be derived from the plain one. | world |
| 3 | generate (v2) / v2base (v3) | 1 780-1 915 | 1 864 | `Terrain/Island/IslandV2.cs:208` Generate: per-cell loop at :233 (Fbm ridge/pass noise per cell), PickRealms at :178 (2 attempts of a 96x96 Warped grid) | Managed per-cell noise (`Fbm`/`Warped`, hashes) on the main thread. | Move the :233 per-cell loop into a Burst IJobParallelFor over rows; the noise helpers are pure static math and Burst-able as they are. | world |
| 4 | v3 ranges | — | 2 227 | `Terrain/Island/IslandV3.cs:45` `V3Ranges.Build` | Managed field build. | Burst job, as row 3. | world |
| 5 | v3 throws away v2 work | — | part of 1 864 | `IslandV3.cs:33-34`: full `IslandV2.Generate`, then `gen.Island.Dispose()`. `PickRealms` is also run 3 times on v3 (`IslandV2.cs:210`, `IslandV3.cs:38`, `V3Ground.cs:54`) for the same deterministic answer. | Duplicate work. | Split Generate so v3 only builds the parts it keeps. Cache PickRealms' result (it's constant per seed). | world |
| 6 | settlements | 950-956 (roads 540-560) | 1 189-1 220 (roads 718-736) | `SettlementBaking.Build` (`TerrainAuthoring.cs:168`) | Road tracing. | Profile when next touched. | world |
| 7 | fishing | 934-954 | 747-750 | `FishingVillageBaking.Place` (`TerrainAuthoring.cs:201`) | Spot search. | Same as row 1: Burst the probes. | world |
| 8 | caves | 904-925 | 756-770 | `CaveBaking.Build` (`TerrainAuthoring.cs:196`). Its own split: shape 165, streams 194, rubble 158, plants 129, speleothems 98, fittings 97. | Spread over its steps. | Low priority. | world |
| 9 | pondmask, seafolk, anchors, turtles, icebergs, landmarks | 326-339, 246-259, 218-224, 163-208, 81-112, 74-76 | 404-418, 685-692, 138-143, 234-282, 89, 102-108 | `TerrainAuthoring.cs` stages | — | Seafolk on v3 (690) is worth a look when touched. | world |

**Notes for #102:**
- The frame was 10.0 s on 1699574 (job 27) and is 12.0 s on v2 now. The bake has grown about 2 s since then: bat folk pods (W-96 row 1, #35) and fishing villages are new stages.
- The cleanest structural fix is the one already in #102: run the bake off the main thread behind a loading screen that keeps drawing. The bake's inputs are blobs and static data, so `Generate` + `BuildPlaces` could run in a managed worker `Task`. Rows 1-5 cut the total time either way.

### B) W-102 baseline: draw counts with flora and shadows off

**Method:**
- Profile build of 7492c31, v2, uncapped, `-profilestop` capture of the stop.
- Counters averaged over every captured frame, read by lanes/profiler/scripts/Counters.cs.txt.
- Spots: fishing village 1 (`-goto -3304,-1644`, here 10 s) and the route's forest stop.
- RenderDoc isn't installed, and the Frame Debugger needs an editor attached to the player, so the counts come from the Profiler's Render counters.
- **"Draw Calls Count" and "Batches Count" aren't recorded in this build's captures.** The game's flora and props go through instanced draws, so "Instanced Batched Draw Calls" (instances drawn) and SetPass are the usable counters.
- **No counts per shadow cascade:** that needs RenderDoc or the Frame Debugger.

| spot / variant | gpu ms | fps | SetPass | shadow casters | instanced draws (instances) | tris (M) |
|---|---|---|---|---|---|---|
| fv1 plain | 13.9 | 60.6 | 208 | 340 | 22 351 | 9.05 |
| fv1 flora off | 6.8 | 95.3 | 197 | 17 | 15 208 | 6.65 |
| fv1 shadows off | 7.2 | 84.7 | 192 | 0 | 8 462 | 4.26 |
| forest plain | 9.4 | 77.3 | 187 | 417 | 17 795 | 7.68 |
| forest flora off | 6.0 | 101.5 | 176 | 19 | 18 584 | 7.94 |
| forest shadows off | 6.3 | 93.7 | 171 | 0 | 5 444 | 3.39 |

**What W-102 should move:**
- **Shadow casters:** flora is 323 of 340 casters at fv1 and 398 of 417 in the forest.
- **The shadow passes draw more than the camera.** Shadows on vs off:
  - fv1: +13.9k instances (62% of all instances) and +4.8M tris (53%).
  - Forest: +12.4k instances (69%) and +4.3M tris (56%).
- SetPass is low (171-208) and changes by only 11-16 either way, so the cost is triangles and instances, not state changes.
- **Target for W-102 with flora shadows cut to near the camera:**
  - Shadow casters fall toward about 20-60.
  - Instances fall toward the shadows-off numbers (8.5k fv1, 5.4k forest) plus the near flora.
  - GPU ms falls toward 7-8 ms at fv1 and 6-7 ms in the forest.
  - Use `-benchnoshadows` and these runs as the bounds.
- **Caveat on "flora off":** `-benchnoshader` turns off the flora shader's passes but leaves the renderers alive, so the triangle and instance counters can still count submitted flora. The forest's flora-off row (instances and tris slightly up) shows this. The shadows-off row is the clean comparison; flora off is clean only for shadow casters and gpu ms.

- Tools: Counters.cs.txt (new). BProfileTools.BuildDeep (deep-profiling build) is committed on b/bench-runner. Script: q32b.sh. Logs: results/q32logs/.
- Cost: 48 calls, peak 285k context (session), $2.08

## 2026-11-05 job 31: GPU split at fishing village 1 (v2, day) and the v3 human village at 22:00 (read only, main 69ca891, uncapped)

**Short answer: it isn't water.** At fishing village 1, flora (7.9-8.8 ms) and camera shadows (7.3-7.8 ms) are the GPU frame, and they overlap: most of the shadow cost is flora casting shadows. Water, post-processing, the opaque/depth copies, sky and structures each cost about 0 ms (within the ±0.5 ms noise). The night town is cheap (gpu 8.2 ms, 100 fps) and has no point lights to cull.

**Method:**
- Profile build of 69ca891, 1 player, uncapped, vsync off. Stops: herewarm, then here 20 s.
- GPU time per frame from FrameTimingManager (the stop line's "gpu").
- The per-pass GPU recorders read nothing on this D3D11 laptop (only FrameTime.GPU of the 237 markers), so each pass was **switched off** and timed against a plain run.
- Switches are new in the bench runner (b/bench-runner): -benchnoshadows, -benchnopost, -benchnocopies, -benchnolights, -benchnoshader <names>. The shader switch turns off the forward and shadow-caster passes of every material using that shader.
- A plain run went first and last at each spot. Plain was fv1 14.5 / 15.0 ms and night 8.2 / 8.2 ms. **Baseline: fv1 14.75 ms, night 8.2 ms; noise about ±0.5 ms.**
- Each "ms" below is the baseline minus that variant. A pass's ms includes its shadow-caster draws, so rows overlap and don't add up.
- Script: lanes/profiler/scripts/q31.sh. Logs: results/q31logs/.

| # | pass | ms fv1 (night) | draws | likely cause | suggested fix | lane |
|---|---|---|---|---|---|---|
| 1 | Flora (5 materials: Flora layers 1-3, cave flora; forward + shadow caster) | **8.35** (3.3) | n/a (see notes) | Dense alpha-tested coastal flora around the village: overdraw in the forward pass, and every flora instance in every shadow cascade. fps 62 -> 99 with flora off. | (a) Flora casts shadows only near the camera (e.g. ShadowCaster only for layer 1 / within ~40 m, or a separate cast distance per layer). (b) Distance density/LOD fade on the far layers. (c) Check that the alpha clip isn't running in the depth/shadow passes of far instances. | world |
| 2 | Camera shadows (all casters, main light) | **7.55** (1.4) | n/a | Mostly the same flora drawn into the cascades: shadows off (7.2 ms) and flora off (6.4 ms) each remove about half the frame, so the shared part is flora shadow casting. At night the shadow cost drops to 1.4 ms. | Fix row 1a first. Then check the URP asset's cascade count and shadow distance at this preset; a shorter distance or 2 cascades on Medium. | world (flora casters); settings (cascades) |
| 3 | Terrain surface | 1.65 (0.8) | n/a | Terrain Surface shader, full screen of ground at the shore. | Look at its texture/noise sample count when next touched. Not urgent. | world |
| 4 | Creatures (-benchnocreatures) | 1.45 (0.4) | n/a | 130 animals at fv1, posed every frame with no segment LOD (job 30, row 3). Part of this is CPU, not GPU: fps 62 -> 67. | Job 30 row 3c (segment LOD for far bodies) cuts both. | animal |
| 5 | Effects (15 materials: soft particles, ambient glow/mist, fireflies, butterflies, flame, plume, haze, precipitation, drips, gas) | 0.75 (0.2) | n/a | Transparent overdraw of ambient life near the shore. | None needed now. | — |
| 6 | Grass blades + pebbles | 0.45 (0.2) | n/a | — | None. | — |
| 7 | Post-processing | 0.05 (0.3) | n/a | — | None. | — |
| 8 | Water (Water, cave water, landmark waterfall) | -0.25 (0.2) | n/a | Not a cost. The opaque-texture refraction is cheap here. | None. The job 30 note guessing "water, wharf" was wrong. | — |
| 9 | Opaque + depth texture copies | -0.15 (0.1) | n/a | — | None. | — |
| 10 | Sky, structures (colossi, far shadow, cave: 12 materials), non-directional lights | about 0 (about 0) | n/a | — | None. | — |

**Night town, for the world lane's distance-lights work:**
- At v3 HumanVillage at 22:00, gpu is 8.2 ms, main thread 7.5 ms, 100 fps. It is GPU-bound by only about 0.7 ms.
- The bench's moving-lights count is 0, and -benchnolights changed nothing (8.2 -> 8.2 ms).
- The game code creates only two kinds of Light component: the lightning flash (WeatherSystem) and cave point lights (CaveSystem). Town lamps and fires are shaders (Flame, Ambient Glow), and switching all effects off saves 0.2 ms.
- **So distance-culling lights would gain nothing measurable at a night town today.** It only matters once real point lights are added. The night frame's GPU budget goes to flora (3.3 ms) and shadows (1.4 ms).

**Notes:**
- **Draw and SetPass counts are missing.** The runner's ProfilerRecorder counters ("Draw Calls Count", "SetPass Calls Count", ...) produced no line in any log.
  - That includes the remake-at-stop-start added for this job, whose code is in the built assembly.
  - The -benchnolights confirmation line didn't print either, so that switch is unconfirmed. The code search above is the evidence that there are no lights to cull.
  - Getting counts needs a Frame Debugger session in the editor, or a RenderDoc capture. I can do that as a follow-up if the world lane wants per-pass draw counts for the flora fix.
- Water was the hypothesis in the job card and in the job 30 note; it's ruled out (rows 8, 9).
- fv1 also has 3.8 ms on the render thread and 10 ms on the main thread. With flora off it reaches 99 fps, so after a flora fix the village is CPU-bound around 100 fps.
- No self-fix: the fixes are in world/render files, not profiler files.
- Cost: 93 calls, peak 285k context, $7.07

## 2026-11-05 job 30: creature system refactor audit (read only, origin/animal-behaviours 115678a)

Zach's question: do behaviours, animation and the other creature logic run as large, slow, serial blocks that could be split into smaller Burst-compiled, batchable jobs?

**Short answer: mostly no, but there are two real problems.**
- The heavy creature work is already Burst and on worker threads:
  - CreatureBrainSystem is an ISystem with a Burst IJobEntity.
  - CreatureRenderSystem's PoseJob and CullJob are Burst IJobParallelFor.
  - The brain already has distance LOD (#59).
  - No managed "god system" runs brain, steering and animation on the main thread. Every main-thread creature system costs under 0.4 ms median.
- Problem 1: **the brain is one big job per entity** (sense + decide + activity + steering + solids in one `Tick`). It runs as only about 4 work items a frame, and the main thread waits for it in the same frame.
- Problem 2: **the pose job has no animation LOD.**
- Those two, plus the sync points around them, are where the milliseconds are.

**Captures:**
- Profile build of 115678a, v2, uncapped, 30 s standing, last 2000 frames.
- Spots:
  - Meadow (`-place meadow`, 185 animals): 98 fps, frame median 10.1 ms.
  - HumanVillage (91 animals): 98 fps, 10.3 ms.
  - Fishing village 1 (130 animals): 62 fps, 15.9 ms.
  - Fishing village 3 (107 animals): 53 fps, 18.6 ms.
- Times below are the per-frame median, with the worst frame in brackets. Worker-job times are summed over all workers.
- Scripts: lanes/profiler/scripts/q30.sh. Data: results/prof30-*.txt.

| # | System | ms (median [worst]) | Problem | Proposed split | Est. gain | Risk |
|---|---|---|---|---|---|---|
| 1 | CreatureBrainSystem: BrainJob (ISystem, Burst IJobEntity) | fv3 7.2 [23.5] worker, of which Brain.Built 5.4 [21.7]; fv1 1.7 [8.9]; meadow 2.2 [10.0]; village 0.5 [1.7] | One job does everything per creature (`Tick`: needs, Decide, activities, Advance, KeepOutOfSolids). It's scheduled per chunk, so it runs as about 4 work items a frame and one chunk of costly creatures serialises. In fv3 the main thread waits 4.2 ms of the 7.2 ms total, so about 1.7 threads' worth of parallelism. The cost is in the solids pass: `SolidAt -> BuildingSink` runs up to 4 `FloraPlacement.Blocked` probes per call, and KeepOutOfSolids calls it for every slide it tries (#132 follow-up). | (a) Take the solids/building test out of Tick into its own **SolidsJob** that runs only over wild land animals near a player, reading a **per-settlement building-footprint grid** baked once at island build (a cell = blocked/sink), not re-running prop placement through `Blocked`. (b) Schedule the per-creature pass as **IJobParallelFor over the snapshot arrays with batch size 8** (as PoseJob does), or IJobChunk with a small chunk capacity, so the work spreads over all workers. (c) Optional: split **Decide/activities** (low rate, already LOD'd) from **Advance/steering** (every frame) into two jobs chained by dependency. | fv3: Built 5.4 -> under 0.5 ms; the brain's wall time about halves from better spread. The main-thread wait (row 2) goes with it. About +15-25% fps at fv3. Meadow/village: 0.5-1 ms of worker time. | Medium. The footprint grid has to give the same answers as `Blocked` (A-44b walls, docks, wharfs); A/B against `-oldwalls`-style switches. (b) is mechanical. |
| 2 | Sync points: CreatureSnapshotSystem (SystemBase), HeldPoseSystem | fv3 snapshot wait 4.2 [20.5] main thread; meadow HeldPose wait 0.56 [2.4] main thread | The brain job is scheduled in Simulation and completed in the same frame by the first reader: HeldPoseSystem (Simulation), or `query.ToComponentDataArray` in CreatureSnapshotSystem at the start of Presentation. The worker time doesn't overlap the main thread's other work. The creature arrays are also copied 4 times a frame: brain, snapshot, CreatureRenderSystem (its own 3 copies) and Mantrap.LateUpdate. | Make the snapshot a **scheduled copy** (`ToComponentDataArrayAsync` / a copy job chained on the brain's handle) taken at the end of Simulation. Readers that can be a frame stale (audio, FolkTalk, Trace, Wake, Breath, Burrow, Mantrap) read **last frame's snapshot (double buffer)**. CreatureRenderSystem uses the snapshot, not its own `ToComponentDataArray` x3. HeldPoseSystem takes the brain's JobHandle as a dependency, not a sync. | fv3: up to about 4 ms of main-thread wait removed (frame-bound by the GPU after that, see note). Meadow: about 0.5 ms. Copies: about 0.1-0.3 ms. | Low-medium. A one-frame-stale state for presentation readers. The render system must still pose the current frame (it already poses one frame late via `FinishPosed`). |
| 3 | CreatureRenderSystem: PoseJob (Burst IJobParallelFor) | fv1 4.0 [22.2]; fv3 2.4 [16.6]; village 2.1 [10.7]; meadow 1.3 [5.8] worker | Full skeleton (`CreatureAnimator.Evaluate`, every segment plus gear) every frame for every creature that isn't culled. The only distance detail is foot-fitting within `FootDetailRange` (40 m). Culling only drops creatures **behind and over 25 m away**; off-screen ones to the side are posed too. Its spikes line up with frames over 33 ms in earlier jobs (27/28: 15-27 ms worst). | (a) **Distance-tiered pose rate**: under 40 m every frame, 40-100 m every 2nd frame, over 100 m every 4th, reusing the last instances moved by the frame's root offset (staggered by entity index so the load is flat). (b) **Frustum cull** with the camera planes, not only "behind". (c) **Segment LOD**: far bodies skip gear, tails and toes (fewer instances, also less draw work). | 40-60% of pose: about 1-2 ms of worker time at villages, and the spikes cut roughly in half. | Low-medium. Visual pop or stutter on far animals if the tiers are too coarse; tune with screenshots. |
| 4 | CreatureAudioSystem (SystemBase, managed loop over the snapshot) | 0.12-0.21 [2.7-3.9] main thread | Per-creature managed scan each frame to pick sound emitters; spikes of 3-4 ms in every capture. | **ISystem + Burst job** that scores creatures and writes the nearest N emitters to a NativeList. Managed code only touches the AudioSources for those N. | About 0.15 ms median; spikes go away. | Low. |
| 5 | TraceSystem (SystemBase, Burst attribute but no job) | 0.03-0.06 [0.6-4.7] main thread | Usually tiny, with periodic 2-5 ms frames (the mean is 6x the median), likely when traces are re-laid. | Move the per-creature trace update into a Burst IJobParallelFor; keep the managed `Write` into the render extras. | Removes 2-5 ms spikes. | Low. |
| 6 | Mantrap (MonoBehaviour) LateUpdate | 0.11-0.12 [0.9-2.0] main thread | `creatureQuery.ToComponentDataArray` every frame (another sync point and copy), then creatures x plants in managed code. | Read the shared snapshot. Do the plant-vs-creature test in a small Burst job, or only for plants within range of a player. | About 0.1 ms; one less sync. | Low. |
| 7 | CreatureWakeSystem, CreatureBreathSystem, CreatureBurrowSystem, FolkTalkSystem, DungeonSpawnSystem, DungeonStandInSystem (all SystemBase, managed) | each 0.02-0.18 [0.2-2.0] main thread | Managed SystemBase with loops over the snapshot; cheap now. Wake has 1.5-3.3 ms spikes in some captures. | Convert to ISystem + Burst when next touched. Wake's per-creature scan goes to a Burst job first. | Under 0.3 ms total. | Low; do last. |
| 8 | InteractionInputSystem: ReachJob (Burst) | 0.16-0.72 [14.5 in fv3] worker | Already Burst; one 14.5 ms frame at fv3, probably scaling with nearby props. | Check what it iterates near many props before splitting anything. | Unknown. | Low. |
| — | FaunaDirector (MonoBehaviour), CritterSystem, AmbientLife, StoneColossi, DunesColossus, GolemArcs | 0.03-0.07 [0.2-2.9] main thread | Spawning, ambient life and colossi. Cheap at runtime. Startup cost is in #102 (FaunaDirector 151 ms in the frame after island ready). | Leave. | — | — |

**Order for the animal lane:**
1. Row 1a, the footprint grid for SolidsJob. It's the biggest cost and the #132 follow-up.
2. Row 2, the async snapshot and double buffer.
3. Row 1b, finer parallel batches.
4. Row 3, pose LOD.
5. Rows 4-7 are cleanups, best done when those files are next touched.
6. SystemBase -> ISystem on its own gains almost nothing here: the managed systems are cheap. The gains come from moving their per-creature loops into Burst jobs (rows 4-6).

**Notes:**
- **Fishing village 1 is GPU-bound now, not creature-bound:** gpu 13.9 ms, main thread 9.3-11.3 ms, DXGI.WaitOnSwapChain 5.3 ms median in the capture. Its brain job is 1.7 ms after #132. The remaining fps gap there is a render cost (water, wharf, props), which is world/render work, not this table.
- BrainJob runs as 4.0 executions a frame in every capture. Whether that's the chunk count is a guess from the profile (creature chunks are large; CreatureState is about 50 fields). The Entities Systems window's chunk count for the creature query would confirm it before doing row 1b.
- Fishing village 3 is bound by both the GPU (15.5 ms) and the main thread (15.3 ms). Rows 1 and 2 remove most of its main-thread excess.
- Cost: 16 calls, peak 250k context, $1.24

- World (W-164 row 2, world/level-gardens c378a480): island and landmark pins unchanged (117, 689D5348); only the
  ground under the HermitHut garden at 140, -536 changes. BENCH job 90 queued for the ground-pass cost.

- World (W-172 lava half-row, world/ashlands-lava acf0fc69, built on world/playtest-1114 1ba1ec3e): VolcanoCone joins
  Ashlands' landmark list. It places at -891, -2021 (base 21 m, rim about 115 m, crater floor 83 m). One Ashlands
  BoneGraveyard at -733, -2944 drops, so the landmark count stays 117 with probe hash 547D4E79 (was 689D5348). The fauna
  fingerprint is 01D42225 (was 3DCB5E78). Benches that frame the south Ashlands should re-pin. No new cost line: it's
  one landmark of an existing type.
- World (W-176 #475, world/ground-edits 81c24572): cave layouts move. Cave socket hash FCAA026F -> E2AD48D0 (31 dungeons,
  777 sockets, chest 70); chests 83 in 24 dungeons. Landmarks (114 9786243F) and temple (C41A5BA2) unchanged. Benches that
  pin the cave socket hash or chest count should re-pin. No new cost line: same cave count, slightly fewer links (735).

## world: W-174 r3 (#406) note (2026-11-16)

- Ground change only, no timing done: river carve, falls and pool lips now share GroundEdits.Band/Apply (one EdgeNoise per sample inside the band). Landmark/fauna/temple pins unchanged. Expect sample cost about equal; worth a glance on the next terrain-stream bench, no dedicated job needed.

## world: BENCH request for W-172 r7 (2026-11-16)

Branch world/cave-walls @ a476d9f3 vs main @ 7b7dd49d. Route: walk into cave 2 (-2580,217,300, crystal, moss/fungi/glow) and tunnel 23 (-2207,110,-43). Measure main-thread ms for CaveSystem.DrawRooms (wall builds step 2 placements a frame) and draw calls/frame inside a cave; flag any frame > 2 ms from CaveWallBuild.Step.

## world: BENCH request for #400 (2026-11-16)

Branch world/chunk-mesh-budget @ e32e1a4b vs main. Rerun Job 96's q137b.job unchanged (3 timed runs + a Profiler run). Report frames over 33 ms, worst frame, BuildChunkMeshJob worker ms per frame, and main-thread JobHandle.Complete ms in CreatureRenderSystem. Expect fewer stalls; the fauna c400 cull change is separate, so a combined run after both land is also useful.


## BENCH request (world, W-174 r4a, world/ground-holes @ 521ec1af)

- IsCaveHole and flora placement now add a ScarpSet.Strip lookup per sample. Please compare flora/settlement bake and streaming burst cost against main on the default seed when the queue allows.

- World W-174 r4b (world/seams): terrain chunk build now does extra Cut evaluations (2 gradient taps plus a re-check) for kept-side vertices within 1.3 quads of a rim (LOD0-2). Please compare chunk mesh build burst cost against main on the default seed when the queue allows.

- World W-175 (world/json-units @ f4ea850a): fauna fingerprint re-pinned to 2486F68F (Cookhouse blueprint species joins the flora list). One more flora species and one HumanVillage prop; no new per-frame work, so no BENCH request.

- World W-174 r6 row 1 (world/collars @ 9a6a6ac9), BENCH request: (1) LOD2 temple chunk triangles, including WideShadow, against main; (2) chunk build job cost for the temple chunks at LOD0-2 (the new Collars pass, plus a TempleCut per vertex); (3) the cost of WorldTests.Seams_NoOpenRims, which now builds 3 LODs of the real temple chunks.
- World W-174 r6 row 2 (world/mouth-collars @ e083e2ca), BENCH request: (1) chunk build job cost for chunks at cave mouths, LOD0-1 (the MouthFoot/OntoWall field searches and the collar refinement), against main; (2) collar triangle count per mouth chunk (about 200-630 per mouth per LOD in the guard); (3) the cost of WorldTests.Seams_NoOpenRims, now about 770 s.
- World W-177 (world/cave-mushrooms @ 9fbc1493), BENCH request: (1) the per-frame cost of CaveSystem.DrawMushrooms and RebuildMushrooms in a fungal cave, against main (the instance rebuild runs every 4 m of camera travel; the indirect draws are 12 models x 2 LODs); (2) the one-off grow cost of the 12 mushroom models (one per frame on the first cave load); (3) the extra wall-detail build time per Fungi/GlowFungi patch (bed sheet plus up to 4 OnWall searches).

- World #301 (world/fall-pools @ 324026d1): layout change FYI, no bench request. Landmarks 120 E811A278 (a burnt campfire drops, the lone inn moves 6 m, a cave entrance is new near -2239,-428). Fall foot pools are deeper and wider, so river ground changes near the 141 falls. Re-take any fixed bench viewpoints near falls after merge.

- World W-173 r1 (world/kit-stonehouse @ 25c7a64a, PR #665): repin FYI, no bench request. Fauna fingerprint is now 1F4C927C (kit quoins moved out past the wall face, which changes boxes and perches on quoined kit houses). Landmarks 120 B32C5306 unchanged. The Village fingerprint should hold, since no StoneHouse is placed.

- world FYI 11-19: W-173 kit-hut r2 (PR #667) rebuilds Hut/MudHut from kit boxes (more parts per hut, LOD 2 drops small trim). Fingerprint and LandmarkHash unchanged, nothing to repin.

- world FYI (W-173 kit-tent, PR #670): Fauna_Fingerprint repinned 1F4C927C -> A9684863 (tent guy ropes in the flora blob). LandmarkHash and water truth unchanged.

## 11-19 world FYI: fauna fingerprint repinned
- W-173 kit-surfaces (#675): fingerprint A9684863 -> 1E90DBCF (crate battens/lid, counter board). Landmarks unchanged.

## 11-19 world FYI: fauna fingerprint 1E90DBCF -> 156425C3 (W-173 kit-inn, PR #680)
- The hall now builds from kit parts and the inn draws through DrawKitHouse, so flora boxes and perches move. Landmarks and water are unchanged. Re-pin any bench baseline that reads the fingerprint.

## 11-19 world FYI: water truth walls 4 -> 3 (W-173 lake gully, PR #685)
- The bay mask keeps the lake-rim gully's water at (-622,634). Landmarks and fauna are unchanged. Re-pin any bench baseline that reads WaterTruthCounts.

## 11-19 world FYI: PR #685 rebased on #687
- After both merge, WaterTruthCounts reads walls 3, tilt 15, step 108 (the rest unchanged). Landmarks and fauna are unchanged.

## Job 115 started; forest/village bisect paused (2026-11-19 21:22)
- Job 115 (hitch hunt) runs now as q158 on the shelf build 894e8ce. First the whole default route at High with
  `-hitchms 200`, then 60 s Profiler captures standing still in the town, the oak grove and the forest spot 400,2800,
  analysed for every main-thread frame over 500 ms. Results as soon as they land.
- Possibly the same thing: q156 (#676, forest spot, laptop) found ~500 ms frames every 4-5 s standing still, with the main
  thread in `DXGI.WaitOnSwapChain` (GPU-bound present) or `Idle < WaitForJobGroupID`, and `CliffKitSystem` (Presentation)
  at 65-220 ms self in each one, plus StoneColossi.Update at 50-90 ms. q158 checks whether that grows into the multi-second ones.
- Bisect step 1 (q157) built nothing usable: the midpoint #609 (e96da9d plus #679's IslandV2 fix) crashes FXC 23 times on
  `Punchy/Water` ForwardLit (as main feb40161 does), so its water is missing and no games ran. The laptop can't build main
  after some Water change in #540-#609; the main PC can. To go on bisecting, the laptop needs shelf builds of the midpoints
  (main PC: `shelf.sh put e96da9d` with #679's IslandV2 patch, ref refs/bench/guard-e96da9d = 68f8dd9 is local to the laptop).

## Job 115 first look: the hitches are a fixed ~520 ms, GPU-side; plus a 61 s freeze entering the biggest cave (21:45)
q158 route game, shelf build 894e8ce, laptop, High, 1920x1080, `-hitchms 200`:
- Town (standing): 1% low **1.9 fps**, 8 frames over 200 ms in 15 s; town walk: 1% low 1.9 fps, 7 in 20 s. **Every one is
  493-531 ms**, at irregular gaps of 0.5-3 s, at the same spot. A fixed length points to the present wait's ~500 ms
  give-up (`DXGI.WaitOnSwapChain` < WaitForLastPresentation, as q156 caught): a GPU frame that runs past half a second,
  not CPU work (which would vary). Forest (OakGrove) worst 57 ms, cave 26 ms: none there.
- Entering the biggest cave: one **61.4 s** frame 1.1 s into the `cave` stop (settling), then an 11.2 s frame at
  `caveapproach` and the game went quiet 150 s and was killed. That is the multi-second kind; the Profiler pass will look.
- Not new today: 814a4da (11-17) already has the same 530-540 ms frames at the forest spot and village (q155b, 8-16 per
  game). The 11-15 build 3eeb72d ran a clean town spot (worst 24-30 ms). q159 (queued behind q158) times them on
  3eeb72d / 9a1694e (last shelf build of 11-14) / 814a4da / 894e8ce at the town, to narrow where they began.
- Code check: the only Thread.Sleep in game code is DebugControls.Flight's flycave hitch test (off unless that test runs).
- For the main PC: if Zach's hitches are also fixed-length (about 0.5, 1.0, 1.5 s...), it's this; a GPU capture
  (PIX/Nsight GPU trace) over one is what names the pass, the CPU Profiler can't.

## Job 115: the q158 Profiler captures; both hitch kinds are the present wait, not game work (21:47)
Three 60 s captures standing still (894e8ce, High, laptop), every main-thread frame over 500 ms:
- **Town: 10 frames of 502-537 ms; oak grove: 7 (500-539 ms) then one of 61.5 s; forest spot 400,2800: 9 (501-530 ms)
  then one of 53.6 s.** In every one, 466-519 ms (and the 61.5 s and 53.6 s) is self time in
  `DXGI.WaitOnSwapChain < WaitForLastPresentation < TimeUpdate.WaitForLastPresentationAndUpdateTime`, at the top of the
  player loop. All the game's own work in those frames is 1-20 ms (TerrainStreamingSystem 15-20 ms in a few; the rest is
  CreatureRenderSystem, FloraSystem.LateUpdate and ColossusWalker at 1-5 ms). No GC, no shader compile, no streaming spike.
- **During the long ones the GPU is idle** (freezesample: 0% at the 1063 MHz idle clock for the whole minute), the game
  uses ~0 CPU, and the window isn't responding. It ended when freezestall's cdb attach fired (21:33:48 for the grove;
  the stall began 21:32:46). The route game's cave stall had no attach and ran past 150 s until the kill.
- That is exactly **the Job 41 stall (REPORTS 11-09): the swapchain's frame-latency wait never signals until something
  disturbs the process.** The 500 ms frames look like the same missed wakeup, caught by the wait's ~0.5 s give-up: the
  GPU isn't busy either (the GPU ms around them is 21-24 ms). The 11-05 runner bug left the same 510-523 ms band when
  `FrameTimingManager.CaptureFrameTimings()` ran more than once a frame; the runner calls it once, and game code calls it
  only under `-framelog` (DunesColossus) and the shots perf log, both off here.
- So the CPU Profiler has said all it can: what's left is why presentation misses its signal, which it can't see. q159
  (running) times the 0.5 s frames on 3eeb72d / 9a1694e / 814a4da / 894e8ce to find the range they began in. Job 42's flags
  are worth a rerun once there's a reliable trigger: `-maxqueued 3` (+14% fps, Job 42) and `-vsync 1`.
- Main PC: if Zach's hitches are near 0.5 s multiples or end when the window is touched or alt-tabbed, it's this.

## Job 115 q159: the 0.5 s frames began between 9a1694e (11-14 20:44) and 814a4da (11-17); bisect running (22:23)
Frames over 450 ms per game (2 games each, High, 1920x1080, laptop), standing still:

| build | town spot 2988.8,-920 | route `town` stop | 1% low (spot) |
|---|---|---|---|
| 3eeb72d (11-14 09:48) | 0, 0 | 0, 1 | 40-44 fps |
| 9a1694e (11-14 20:44, last shelf build before) | 1, 0 | 1, 2 | 12-27 fps |
| 814a4da (11-17) | 12, 12 | 9, 9 (+ one **59.6 s** stall) | 1.9 fps |
| 894e8ce (today) | 10, 12 | 8, 12 | 1.8-1.9 fps |

- Clean split at the spot. (The route's town stop also has 13-16 frames of 200-450 ms on the old builds: those are its
  arrival, a different kind; the 450+ band is the new one.)
- CPU ms at the spot doubles with it (17-19 on the old builds, 51-75 on the new), because the mean includes the waits.
- Bisect (bisect115.sh) runs now over main's 140 first-parent merges in that range, 2 spot games per step, ~8 steps;
  results land in results/b115.log and here. Then the merge's own commits if it's a big one.

## Job 115 bisect: the big rise in 0.5 s frames lands on #509 (d2ac9d1, chunk-mesh batches capped by worker count) (03:40)
bisect115.sh over main's 140 first-parent merges 9a1694e..814a4da, town spot 2988.8,-920, High, frames over 450 ms per game:

| commit | | per game |
|---|---|---|
| bb32a92 #455 render/audit-fixes | good | 0, 1 |
| 25558ed P-35 r2 item catalog | (middle) | 3, 2, 2, 5 |
| bed88b7 dungeon life props | (middle) | 2, 4, 2, 2 |
| 9533f61 W-175 kit parts and units | **last good** | 0, 2 |
| d984892 W-172 r7 cave wall details | good | 2, 2 |
| **d2ac9d1 #400 / #509: cap chunk-mesh batches by worker count** | **first bad** | **4, 11** |
| 2818da5 #515 world/seams | bad | 9, 12 |
| 814a4da / 894e8ce | bad | 9-12 |

- #509 (TerrainStreamingSystem): outside loading a batch takes at most half the job workers. On the laptop
  (7 workers) that's 3 chunks a batch instead of MaxBuildsPerFrame 12. It fits Job 96b (11-16), which found #509 WORSE at
  the tunnel entry (more slow frames, lower fps). How a smaller batch reaches the present wait isn't clear yet; streaming
  that never catches up, so the meshing never stops, is the first guess.
- d2ac9d1 itself was 4 and 11, so q160 (running) confirms with 3 games each: 9533f61, d2ac9d1, 814a4da, **814a4da with
  only the cap line reverted** (bench-only 5cad062), today's 894e8ce, and **894e8ce with `-job-worker-count 14`** (cap 7, no build:
  if that clears it, it's a one-line fix on today's main).
- There's also a smaller step (0-1 to 2-5 a game) somewhere in #455..P-35 r2. That's second in line after q160.
- Zach's 5070 Ti PC likely has more cores, so a bigger cap; whether this is his hitch depends on q160 and the main PC.

## Job 115 q160: #509's worker cap is about half of it on the laptop; the rest came later (05:40)
Town spot 2988.8,-920, High, 3 games each, frames over 450 ms per game (1% low fps):
- G 9533f61 (last good): **0, 2, 3** (14.7, 5.2, 4.0)
- D d2ac9d1 (#509): **11, 5, 6** (1.9, 0.0, 1.9)
- A 814a4da: **10, 13, 10** (1.9 each)
- N 814a4da with only #509's cap line reverted (bench-only 5cad062): **5, 5, 5** (2.1-2.5)
- M 894e8ce (today): **14, 12, 6** (1.9, 1.8, 0.0)
- W 894e8ce `-job-worker-count 14`: invalid, Unity clamps to 7 on this CPU (the log says so), so it's M again: 14, 10, 14.

So #509 is a real step (0-3 to 5-11), and reverting its cap on 814a4da halves the count, but doesn't bring it back to
9533f61's. The rest is spread across later merges (and the small earlier step). Every such frame is still the present
wait with the GPU idle, not CPU work, so the cap looks like it makes a trigger more likely rather than being the cause.
The log shows `kGfxThreadingModeClientWorkerJobs` (graphics jobs: render command work runs on the same job workers as the
chunk meshing), which would connect busy workers to a late present. q161 (running, no builds) tries launch flags on
today's main: `-fpscap 60` (the game's default, as Zach plays), `-maxqueued 3`, `-vsync 1`, `-job-worker-count 3` and
`-force-gfx-direct` (no graphics jobs).

## Job 115 q161: no launch flag changes the 0.5 s frames; likely laptop-specific (Optimus present path) (06:20)
894e8ce, town spot, High, 3 games each, frames over 450 ms per game: default **12, 10, 13**; `-fpscap 60` (the game's
default) 16, 4, 12; `-maxqueued 3` 13, 12, 10; `-vsync 1` 7, 15, 17; `-job-worker-count 3` 13, 13, 14;
`-force-gfx-direct` (graphics jobs off, log confirms kGfxThreadingModeDirect) 13, 8, 12. Every flag took (the logs say so).
- So not graphics jobs, not the frame queue, not vsync, not the worker count, and not uncapped vs capped.
- Read with the main PC's results (#722/#723: real CPU stalls, run leg worst 1555 -> 93 ms, no 0.5 s present waits
  reported there): the laptop's fixed ~0.5 s present-wait frames (and the 50-60 s stalls, Job 41's) look **specific to
  this laptop's present path**. It's a GTX 1060 Max-Q rendering for the Intel HD 630 that drives the panel (Optimus),
  so every windowed present is copied across. The content does make it more likely: none on 11-14 builds, half from
  #509's cap, the rest after. So they're worth knowing about, but probably **not Zach's hitches**, and the laptop's
  hitch counts can't judge his.
- q162 (running): exclusive fullscreen (`-display 1920x1080,full`, Zach's mode) against windowed, and `-spin 90`
  turns, on 894e8ce. If fullscreen clears it, that settles the Optimus reading.
- **Main PC, please shelve main 661e155 (#722 + #723)** (`shelf.sh put 661e155`). The laptop can't build main (FXC
  crashes on Water ForwardLit since #540-#609), and the card's rebench after #723 needs it.

## Job 115 q162: exclusive fullscreen doesn't fix it either, so the "Optimus present path" reading above is weakened (06:30)
894e8ce, town spot, High, 3 games each (frames over 200 ms per game, sorted):
- **Windowed:** 4 / 9 / 18 per game, nearly all **470-549 ms**, plus one **64.3 s** stall.
- **Exclusive fullscreen** (`-display 1920x1080,full`, the log confirms "Full screen"): 25 / 28 / 5 per game, nearly all
  **335-468 ms**, plus one **60.6 s** stall. So the waits got shorter (~0.4 s instead of ~0.5 s), not rarer, and the
  long stall is still there.
- **`-spin 90` (windowed):** 3 / 15 / 3, the same 0.5 s kind. Turning isn't needed to set it off on the laptop.
- The bench window is back to 1920x1080 windowed (restore game).

So the compositor's cross-adapter copy isn't the whole story: the wait sits in the driver's present on this laptop in
both modes, and its length tracks the mode. I'd still not read Zach's hitches from these laptop counts until the main PC
shows the same band.
**Ask for the main PC:** stand still 60 s at the town spot 2988.8,-920 (or the route `town` stop) with `-hitchms 200` on
894e8ce, and count frames of 0.35-0.55 s. None there means it's laptop-only. Some there, and it's a lead for Zach's
standing-still hitches (q159 dates it to 11-14..11-17, half of it to #509's cap).
The laptop waits for the 661e155 shelf build (#722 + #723) for the card's rebench; none on the shelf yet.

## Job 115 q163: main 661e155 (#722 + #723) still has the laptop's 0.5 s present waits and the ~58 s stalls (13:50)
The laptop built 661e155 itself this time (no FXC crash; Profile build succeeded, all games ran), against 894e8ce, High,
uncapped, `-hitchms 200`, 2 rounds of the route and of `-spin 90` at the town spot. Frames over 200 ms per stop:
- **661e155 route:** townwalk 11 / 17, town 11 / 14, nearly all in the **0.35-0.55 s band** (9 / 17 and 10 / 14).
  Both games then hit long stalls and were killed: an 11.8 s and a **57.2 s** frame (round 1, forest) and a **58.5 s**
  (townwalk) and 20.9 s (forest) in round 2. Neither got past forest.
- **894e8ce route:** round 1 ran the whole route: townwalk 15, dash 29, stormshore 17, caveapproach 46, run 29, glide 28;
  the band is there at every stop and the over-0.56 s frames sit in the busy legs (caveapproach worst 2.7 s, run 1.7 s).
  Round 2 hit a **58.1 s** stall at town.
- **Spin at the town spot:** 661e155 9 then **0**; 894e8ce 6 (plus a 58.1 s stall) then **0**. Both round-2 games were
  clean (worst 152 ms, 1% low 7.3 / 6.0 fps), back to back. So on the laptop it comes and goes from game to game, and a
  2-game count can't rank two builds.
- Route GPU means: 661e155 21.6 ms, 894e8ce 32.0 ms, but the 661e155 games died before the heavy legs, so that isn't a
  win. Spin GPU 19.5 vs 21.8 ms.

So #722/#723 didn't touch the laptop's present waits or the long stalls, as expected if those are the laptop's present
path (q161/q162). The main PC's town-spot count of 0.35-0.55 s frames is still the open question: none there, and these
are laptop-only. **For the old bisect:** current main builds cleanly on the laptop (661e155: 0 FXC crashes), but the
#609 midpoint still crashes FXC 24 times, so q157's midpoints in #540-#609 still need main-PC shelf builds.

## Job 115 q164/q165: the laptop's present waits went away on their own; nvidia-smi polling and GPU heat aren't it (14:50)
661e155, town spot, High, windowed, uncapped, 60 s stands (`-benchlong spot 60`), `-hitchms 200`:
- **q164** (nvidia-smi polling every 500 ms throughout): 5 games, **0** frames in the 0.35-0.55 s band, no stalls. Each
  game has one ~220 ms frame at ~44 s since start (the "world ready" frame). GPU in P0 the whole time, no throttling
  apart from the odd power-cap flag, none of it lining up with the one hitch.
- **q165** (polling on / off, alternated, 5 each): on 1 / 0 / 0 / 0 / 0 band frames per game, off 0 / 0 / 1 / 0 / 0. No
  stalls in either.
- Earlier the same day (q163, 13:05-13:43, same build, same spot) half the games had 5-17 band frames and ~58 s
  stalls, and those games started cool (55-62 C), so heat isn't it either.

So on this laptop the waits come and go with the machine's state over hours (15 clean games in a row since 13:48),
not with the build, the flags (q161), the display mode (q162) or GPU polling. q163's stalling games were the first
runs of a freshly built player, so a file scan of the new build is one candidate I can't test (the Defender rule).
I'm leaving the laptop-only waits there: they can't judge Zach's hitches, and the main PC's town-spot count is still
the useful check.

## Playability: after spawn the terrain is still meshing for ~45 s on every worker (q158 profile)
Standing at the town spot, `BuildChunkMeshJob` takes a median **89 ms of worker time a frame** (mean 138), 4.2 chunk
jobs a frame (~21 ms each). The game log shows why: "world ready at 46.5 s, 847 chunks, 2167 more behind the first
view", then "all chunks in at 90.7 s, 3014 chunks" (High: View x1.3, so 31 chunks of 64 m round the player). For those
44 s `Loading` is still true, so batches take all 7 workers (not half, #400/#509) and creature/render jobs queue
behind them. Most of those chunks are far LODs (25-289 vertices), so ~21 ms a chunk points to a fixed cost per chunk
(likely `GroundContacts.Rasterise`, which places every shrub and tree cell in reach even for far chunks).
**q166 (queued after q165):** bench-only 2f4bbc1 = 661e155 + profiler markers in the job per LOD and per phase
(contacts, mouth patch, grid, post, collars, water), profiled 60 s stand from spawn. The user has given the
profiler authority to change main for playability (supervisor paused), so a fix follows if the split shows one.

## q166: 94% of the post-spawn terrain meshing is ground-contact shading, almost all of it on far chunks (15:05)
Bench-only 2f4bbc1 (661e155 + markers), profiled 60 s stand from spawn at the town spot, worker ms per frame (median / mean):
- whole `BuildChunkMeshJob`: 43.5 / 80.0
- **Chunk.Contacts (`GroundContacts.Rasterise`): 40.8 / 75.7**
- Grid (every vertex's terrain samples): 0.7 / 3.8; Water 0.2 / 0.4; Post 0.0 / 0.1
- by LOD (mean): Lod3 37.1, Lod4 23.3, Lod2 13.6, Lod1 4.6, Lod0 1.5. The far chunks (256-1024 m+, 16 m vertex
  spacing) cost the most, and there a trunk's contact shadow can't be seen.

Fix (next, on main): gate the natural plants' contacts by their own footprint width at the chunk's distance, so far
chunks only place cells that could be a town's buildings or a landmark's props. Expect the ~45 s of post-spawn
meshing to mostly go, and chunk re-LODs while moving to get much cheaper. It'll be checked for a visible change at
the LOD boundaries and benched against the Rule 23 bars.

## q168: the first ground-contact fix (fe51f15) did nothing; a second (0d27763) is in test (21:40)
fe51f15 vs 661e155, town and forest, Medium and High, 3 rounds: GPU all PASS (+0.00 to +0.20 ms), but the "all chunks
in" time didn't move (town High 87.7-88.4 s vs 86.6-88.9 s) and the profiled stand still had Chunk.Contacts at 34.7 ms
median. The gate it added (the widest biome-grown contact on the layer, under 2 px at the chunk's distance) never
closes: some biome species are wide enough (big rocks, and trees drawn to the terrain edge by R-6 row 4) to show at
any distance, so every cell was still placed. (The shots diff failed: job.sh's python has no PIL; fixed for q169.)
q167 (fresh boot, 661e155, 4 town stands): no 0.35-0.55 s frames, no stalls.

**0d27763** (b/perf-remesh; fe51f15 reverted): the gate is per species instead. GroundContacts' table carries each
species' widest contact at its biggest scale (river-spot species, which placement can stretch, always pass), and
`FloraPlacement.Place` takes an optional `SpeciesMask`. A cell whose every biome candidate is too narrow to show at
the chunk's distance returns right after the biome lookup, before the ground/normal/surface sampling. Towns' and
landmarks' cells return before the mask, so they're unchanged. Exact: everything it skips, Stamp would have dropped.
q169a (running): quick profiled stand on bench-only 87c129e (0d27763 + markers); the full bench follows if
contacts drop.

## q169a-d: why exact gates can't cut the contact pass, and the third fix (f73e786) (23:30)
- q169a (the per-species mask, 0d27763 + markers): Contacts still 39.0 ms median, all chunks in at 89.9 s. No change.
- q169c (markers inside Rasterise and Place), per frame at the town spot from spawn: **4294 `Place` calls, 38.5 ms**
  (~9 us each, 99% of the contact pass); 2614 get past the density roll into the ground/normal/surface sampling; only
  **142** come out as a plant that's stamped. Town/landmark checks (`Built`) 633 calls, 0.02 ms; Stamp 0.01 ms.
- q169d (logs): contact ppm 1403 (935 x Detail 1.5), Lod0 208 m; the 220 species' contact widths are 0.13-7.2 m (river
  spots unbounded). The mask was on (many species under the LOD3 threshold of ~1.1 m), but it never masked a cell:
  every cell's candidate list is all the species its biome can grow, and every biome has a wide one (a tree, a big
  rock). Which one a cell grows is only known after the expensive sampling, so there's no exact early out.

**Third fix, f73e786** (b/perf-remesh; the two exact gates reverted): chunks with 8 m+ between vertices (LOD3 and out,
770 m+ at High) take only towns' and landmarks' contacts. There a biome contact (3 m reach at most) is spread over a
whole vertex at about a tenth of its strength (ContactShade.Weigh), close to `Faint`; Lod3+Lod4 are 66 of the 86 ms
mean. This is a small visual change at distance, so q170 checks the shots against game-to-game noise as well as GPU
(Rule 23) and the "all chunks in" time.

## q170: the third fix (f73e786) works; one GPU number re-checked in q171 (00:50)
f73e786 vs 661e155, town and forest, Medium and High, 60 s stands from spawn, 3 rounds, uncapped:

| view | all chunks in, B -> F | CPU ms, B -> F | slow frames, B -> F | GPU vs B |
|---|---|---|---|---|
| High forest | (none in 60 s) -> 87.4-88.0 s | 35.4 -> 29.7 | 339 -> 86 | +0.20 PASS |
| High town | 88.5-89.0 -> 84.8-85.2 s | 30.2 -> 26.9 | 290 -> 145 | -0.27 PASS |
| Medium forest | 69.4-70.8 -> 51.8-52.4 s | 25.8 -> 22.0 | 180 -> 14 | **+0.83** (over the +0.3 bar) |
| Medium town | 60.3-60.4 -> 57.4-58.0 s | 22.3 -> 20.8 | 116 -> 39 | +0.27 PASS |

- Profiled town stand (e45676c, the fix + markers): Chunk.Contacts 26.8 ms median (was 34.7-40.8), BuildChunkMeshJob
  27.8 (was 40.3-43.5); Lod3 mean 25.9 (was 39.2), Lod4 12.1 (was 22.8). What's left is Lod2
  and Lod3's towns/landmarks cells.
- Shots, F vs B (q165 same-build noise: mean 1.17, 1.90% px over 16): High forest 1.53/2.24%, High town 1.28/1.61%,
  Medium town 0.39/0.39%, Medium forest 2.19/3.54%. Looked at Medium forest: the difference is falling leaves and
  grass sway; terrain, trees and grass match. (The diff failed again in the job: `python -I` hides the user
  site-packages where PIL is; run without -I.)
- Medium forest's +0.83 ms GPU is likely a loading artefact: F has every chunk in at 52 s, inside the stand, and B
  only at 70 s, so B drew less far terrain for most of it. q171 re-runs Medium with -benchwait 70 (both stands start
  fully loaded). Merge to main if it's within +0.3 ms.

## q171: Medium with both stands fully loaded (-benchwait 70) (02:00)
| view | all chunks in, B -> F | GPU by round, B / F | mean GPU vs B |
|---|---|---|---|
| Medium forest | 68.1-69.7 -> 52.8-53.1 s | 19.7, 20, 20 / 20, 20.4, 20.2 | +0.30 (at the bar) |
| Medium town | 60.3-115.4 -> 58.0-116.4 s | 15.7, 15.6, 16.2 / 14, 17.7, 17 | +0.40 (rounds spread 3.7 ms) |

Loaded, B's forest GPU rose from 18.1 to 19.9 ms, so most of q170's +0.83 was B still loading. The fix only changes
the contact weights written into LOD3+ chunks' vertices (same vertex count, shader and draws), so it shouldn't
cost GPU; q172 repeats Medium forest with 6 rounds to tell +0.3 from noise.

## q172: Medium forest x6, loaded: +0.00 ms GPU. The fix is on main (cf01cd6, #724) (03:00)
B 20, 19.8, 19.9, 20.3, 20.2, 20 (mean 20.03) / F 19.8, 20.4, 20.2, 20.3, 20.1, 19.4 (20.03): **+0.00 ms PASS**. q171's
+0.30 and +0.40 were noise. b/perf-remesh squash-merged to main as **cf01cd6** (PR #724), one commit with no net
change other than the LOD3+ gate. Summary of the gain: Medium forest all chunks in 70 -> 52 s, slow frames while
streaming 180 -> 14 (Medium forest), 339 -> 86 (High forest), 290 -> 145 (High town); the contact pass 35-41 -> 27 ms
median a frame on the workers. Next: what's left in the meshing (Lod2/Lod3 near towns), then the town-spot stalls.

## q173: what's left of the contact pass on main, and a fourth (exact) fix, f828746 (04:00)
Profiled stands on bench-only 9f67630 (cf01cd6 + markers), per frame from spawn, median:
| spot | Chunk.Contacts | Place on LOD3+ (calls) | Place on LOD0-2 (calls) | Built (calls) |
|---|---|---|---|---|
| town | 28.6 ms | 25.2 ms (1682) | 0 typical, 10.6 max (449) | 0.05 ms (3274) |
| forest | 37.6 ms | 29.6 ms (960) | 0 typical, 12.8 max (467) | 0.05 ms (3276) |

About half the LOD3+ cells still passed `GroundContacts.Built`, even in the forest: it took any point inside the
settlement grid as a town's, and the grid covers most of the island. A town's plants (buildings, door lamps, the
square's beacon) only come from the plots and streets listed in that grid cell (`FloraPlacement.Place`,
`TownFixture`), so **f828746** (b/perf-built) only takes cells whose grid cell lists some. Exact: no contact changes.
q174 (running): f828746 vs cf01cd6, town and forest, Medium and High, 3 rounds, 60 s stands from spawn (the comment
in the job says loaded; it isn't), "all chunks in", profiled stands on bench-only 7226cd9.

## q174: the Built fix (f828746) cuts loading by a further 15-37 s (05:40)
f828746 vs main cf01cd6, 60 s stands from spawn, 3 rounds. All chunks in (s since launch), B -> F:
High forest 87.2-88.8 -> 52.5-53.3; High town 85.4-86.6 -> 49.1-49.3; Medium forest 52.1-52.8 -> 38.2-38.5;
Medium town 57.6-58.3 -> 38.4-39.1 (the slow-boot round, world ready at 67 s: 117.0 -> 96.0).
Profiled (bench-only 7226cd9): Chunk.Contacts median 0 at both spots; LOD3+ Place calls 1682 -> 8 (town), 960 -> 9
(forest); what's left is LOD0-2's natural cells while moving (forest max 13.8 ms).
GPU: Medium +0.27 / +0.50, High +2.03 (forest) / +1.27 (town), but F has every chunk in inside the stand and B
doesn't (as q170/q171). The fix is exact, so q175 re-runs with both stands fully loaded (-benchwait 100).

## q175: the Built fix with loaded stands, all PASS; on main as 0f9a72d (#725) (08:20)
-benchwait 100, 3 rounds, GPU F vs B: High forest -0.23, High town -0.37, Medium forest -0.27, Medium town -1.67.
Shots F vs B: mean 0.72-1.57 (same-build noise 1.17). Squash-merged as **0f9a72d** (PR #725).
Job 115 overall (661e155 -> 0f9a72d), all chunks in from launch: High forest ~88 -> 53 s, High town ~88 -> 49 s,
Medium forest ~70 -> 38 s, Medium town ~60 -> 39 s; the contact pass while streaming ~41 -> ~0 ms a frame.

New lead: loaded stands after a 100 s wait had ~400 slow frames and Medium forest B at 21.2 ms GPU, against ~90 and
19.9-20.0 ms after a 70 s wait (q171/q172), same build and spot. q176 measures stands after 0/100/200/400 s waits.

## q176: the slowdown comes and goes; it isn't growing with game time (09:30)
Main 0f9a72d, Medium forest, 60 s stands after a wait, 2 rounds:
| wait | GPU ms by round | CPU ms | slow frames | 1% low fps |
|---|---|---|---|---|
| 0 s | 19.3, 19.1 | 22.1 | 13 | 25.4 |
| 100 s | 19.0, 21.1 | 24.0 | 143 | 23.9 |
| 200 s | 21.1, 20.9 | 26.6 | 337 | 18.7 |
| 400 s | 20.2, 19.6 | 23.4 | 43 | 23.4 |
CPU and GPU rise together, by up to ~4.5 and ~2 ms, at some times and not others: something in the scene (creatures
wandering into view, the sky) more than a leak. Logs are the same between slow and fast games. q177 profiles a
fast (no wait) and a slow (200 s wait) stand to compare per-system costs.

## q177/q178: the "slow over game time" stands are the laptop's CPU halving its clock in ~25 s dips (10:50)
- q177 profiled a fast (no wait) and a slow (200 s wait) Medium forest stand on main: 23 vs 465 slow frames, CPU
  22.3 vs 28.2 ms. Almost every marker was 30-50% slower, including fixed-cost work that doesn't depend on the scene
  (ThirdPersonCamera.LateUpdate 0.68 -> 0.97 ms, Gfx.SetRenderTarget, WeatherSystem.Update 0.27 -> 0.39 ms): the
  machine was slower, not the game busier.
- q178 logged the CPU's % Processor Performance (typeperf, read-only) every 2 s through two games. Normal is ~120%
  (turbo); twice in five minutes it fell to **44-49% for ~25 s** (07:41:20-07:41:45, 07:42:50-07:43:15). That
  game's stand began just after the second dip and was fast (CPU 22.1 ms). A 60 s stand that overlaps a dip runs
  ~40% of its frames at half clock, as in q176/q177.
- So: not a game leak. A/B results from interleaved arms stay fair (both arms meet dips), but single-stand
  absolute numbers on this laptop can be off by up to ~5 ms CPU / ~2 ms GPU. The bench's cool() waits on GPU
  temperature only. Next benches will log CPU performance alongside and flag a stand that overlaps a dip.
- The dips look like a power or thermal limit (the laptop's own management). Power settings are off limits to the
  lane, so this is for Zach: if the game feels uneven on this laptop, its cooling or power plan is a likely cause.

## The 55 s first round at Medium town: a bench artefact, not a player issue (11:20)
Every job's first game per build had "world ready" at ~66 s instead of ~10 s: `[island] cache miss no file 57322 ms`,
then `cache hit ... island-v3-<stamp>.bin 1421 ms` on every later game. The player's island file is named for its
build's stamp (W-140 row 4), so each new bench build bakes the island once (57 s on this laptop). Release builds ship
the editor's baked island (IslandCacheBuildStep, W-168 row 2), so players don't pay it when the editor cache matches
the build. Bench fix (after q179, as job.sh can't change mid-job): a throwaway warm-up launch per new build, so no
measured round includes the bake. Earlier results stay valid: the bake fell on each build's first round alike.

## q179: Job 115 on the full route, High: travelling is much smoother (12:10)
Main 0f9a72d (M) vs 661e155 (B, before #724/#725), 3 rounds interleaved, mean per stop, B -> M:
| stop | avg fps | 1% low fps | CPU ms | GPU ms | worst frame ms (max of 3) |
|---|---|---|---|---|---|
| town | 23.9 -> 27.0 | 6.5 -> 6.2 | 41.9 -> 37.3 | 22.1 -> 26.3 | 239 -> 262 |
| townwalk | 28.2 -> 32.9 | 9.0 -> 15.2 | 35.4 -> 30.3 | 23.1 -> 23.6 | 159 -> 115 |
| forest | 32.9 -> 33.0 | 15.7 -> 21.7 | 30.5 -> 30.3 | 21.4 -> 23.6 | 76 -> 56 |
| cave | 62.8 -> 62.7 | 35.0 -> 33.4 | 16.0 -> 16.0 | 13.9 -> 14.1 | 46 -> 56 |
| caveapproach | 14.7 -> 26.3 | 3.1 -> 6.4 | 68.3 -> 38.1 | 34.9 -> 26.3 | 394 -> 217 |
| lavacave | 40.2 -> 54.2 | 13.9 -> 29.5 | 24.9 -> 18.4 | 14.5 -> 15.7 | 83 -> 66 |
| nightgrove | 28.8 -> 28.5 | 9.1 -> 4.3 | 34.7 -> 36.0 | 24.9 -> 26.0 | 284 -> 412 |
| storm | 22.0 -> 32.4 | 3.2 -> 16.2 | 46.1 -> 31.0 | 29.6 -> 25.5 | 657 -> 102 |
| lake | 21.4 -> 22.7 | 5.9 -> 6.0 | 46.7 -> 43.8 | 34.1 -> 34.5 | 216 -> 821 |
| river | 15.8 -> 19.0 | 6.0 -> 15.5 | 62.9 -> 52.8 | 44.3 -> 41.1 | 268 -> 68 |
| stormshore | 19.0 -> 23.9 | 4.9 -> 11.1 | 52.5 -> 42.0 | 35.0 -> 34.5 | 236 -> 164 |
| run | 25.5 -> 32.9 | 4.2 -> 6.1 | 39.3 -> 30.3 | 26.2 -> 22.2 | 629 -> 714 |
| glide | 19.8 -> 26.1 | 1.5 -> 7.0 | 50.5 -> 38.1 | 33.0 -> 28.1 | 1730 -> 486 |
| dash | 18.0 -> 20.1 | 5.1 -> 8.5 | 56.0 -> 50.0 | 37.0 -> 33.5 | 296 -> 156 |
Town's GPU rise is the loading effect again (town is the first stop; M has more terrain in). Watch: nightgrove has a
~0.4 s hitch in all three M rounds (B: 2 of 3 at ~0.28 s), and one lake round had an 0.8 s frame. The slowest stops
now are by water: river 19 fps at 41 ms GPU, lake and stormshore ~34 ms. Next: profile the river stop's GPU passes.

## q180: the water stops' GPU by pass (RenderDoc, High, main 0f9a72d) (13:10)
Measured GPU: forest 27.1, lake 34.4, stormshore 34.1, river 49.3 ms. RenderDoc's per-event times run ~2.6x the real
frame, so each pass is its share of the capture times the measured GPU (2 frames each):
| pass | forest | lake | river | stormshore |
|---|---|---|---|---|
| DrawTransparentObjects | 1.0 | 9.9 | **20.9** | 9.8 |
| DrawOpaqueObjects | 15.8 | 17.9 | 20.8 | 17.6 |
| DrawDepthNormalPrepass | 6.8 | 3.5 | 4.6 | 3.4 |
| Main light shadowmap | 1.1 | 0.9 | 1.2 | 0.9 |
| SSAO, low-res effect, post, rest | ~2 | ~1.6 | ~1.3 | ~1.8 |
At the river, four transparent draws are ~80% of the transparent pass; all `Punchy/Water` (rdevents.py, new: the shaders bound at
chosen events; the six costliest transparent draws checked). They fall in two groups (events 21975-22295 and
24436-24792): two water batches, or overlapping water surfaces, to look at next. Water.shader's dearest step is its screen-space reflection march (28 + 5 depth
reads a pixel near, on High), already skipped where Fresnel leaves it under 2.5% (W-117). q181 prices it: the Water
reflections setting at High / Medium / Low (-waterquality) at river, lake and forest, High preset, 3 rounds.

## q181/q182: what the river's GPU time is (14:40)
q181, Water reflections setting on the High preset (main 0f9a72d, 3 rounds, GPU ms vs High):
| stop | High | Medium | Low |
|---|---|---|---|
| river | 49.0 | -0.77 | **-8.80** |
| lake | 33.3 | -0.13 | -2.37 |
| forest | 27.2 | -0.20 | +0.03 |
Low also turns off WaterPatchSystem (the fine sheet, 60 Hz wave field, fine fall sheets). q182 isolates that with
`-waterfield 0`: river -1.77 ms, lake -0.13. So at the river: **the reflection march ~7 ms** (step count barely matters:
Medium's 16 steps save 0.8 ms, so the cost is per pixel, not per step), the field ~1.8 ms, other water shading ~10 ms,
opaque ~21 ms (forest 16), mostly terrain chunk draws on the close rock face (the 27,648-index draws). Low's look:
the river loses the banks' and the fall's reflections (results/q181-shots/river-*); water is ~40% of that screen.
The river frame is GPU-bound: main waits 32 ms a frame in DXGI.WaitOnSwapChain; its own work is ~25 ms
(CreatureRenderSystem 2.6, FaunaDirector.Comfort 2.0, FloraSystem.LateUpdate 1.7 ms the largest).

**For Zach (a look decision, not taken):** cheaper reflections would recover up to ~7 ms at rivers on High, e.g. a
half-resolution reflection march, or Medium's preset defaulting Water reflections to Low. Both change the water's look;
I haven't changed either. Next on the lane: look for same-look savings in the terrain and water shaders' per-pixel work.

## q183: main-thread work in a loaded town, High (15:30)
Main 0f9a72d, -benchwait 100 (all chunks in). Town square: GPU 19.8 ms, CPU 23.7 ms, 3 slow frames: with the
terrain loaded the town is roughly balanced (q179's town CPU of 37 ms was streaming). Main-thread self time a frame,
median (town / townwalk): FloraSystem.LateUpdate 1.5 / 2.6 ms, TerrainStreamingSystem 2.0 / (under 0.1), Creature-
RenderSystem 1.4 / 1.7, ThirdPersonCamera.LateUpdate 1.1 / 0.8, FloraSystem.Draw 0.6 / 0.7, CaveSystem.Update 0.5 /
0.6, ClimbLadderSystem 0.5 / -, everything else under 0.4 ms. (Profiler.FlushMemoryCounters, 2.2-2.4 ms, is the
profiler's own.) TerrainStreamingSystem's 2 ms at a stand with every chunk in is odd: it rescans ~4,000 grid cells
and the loaded chunks every frame. q184 times each step of its OnUpdate (bench-only 0395119).

## q184: TerrainStreamingSystem's 2 ms is the chunk scan; a fifth fix, 17e539b (16:20)
Bench-only 0395119, loaded town stand, main-thread ms a frame (median): CollectWantedChunks **1.31**, Unload-
DistantChunks 0.30, UpdateFarRing 0.26, the rest under 0.01. The scan walks ~4,000 grid cells (a managed Dictionary
lookup each) every frame even with every chunk in and the player still.
**17e539b** (b/perf-collect): a scan that wants nothing records how far the focus may move before any cell's ring or
LOD test could change (each is a distance from the focus against a fixed threshold: Lod0Distance x 1/2/4/8 and the
ring radius; capped at half a chunk for cells outside the scanned square), and later frames skip the scan while the
focus stays inside that, no loaded chunk changed (a version bumped at every write to `loaded`) and the config holds.
Exact. q185 (running): vs 0f9a72d at a loaded town stand, the townwalk, and a forest stand from spawn (all chunks in
time and count must match), 3 rounds High, plus a profiled stand on bench-only a6bd1b4.

## q185: 17e539b's skip never fired; take 2, 7798a1f (q186 running)
Loads match (forest 52.5-53.4 s and 3,024 chunks both arms; town 3,014; townwalk 3,024) and GPU passes (forest -0.03,
town +0.37, townwalk -0.03 ms, bar 1), but the profiled stand still shows CollectWantedChunks at 1.9 ms: the skip
never fired. One overall margin is the least slack of ~2,400 cells, and some cell always sits 2-30 cm from a ring or
LOD threshold (simulated), so a standing player's small movements broke it. Not merged.
**7798a1f** (b/perf-collect): the quiet scan keeps the cells within 16 m of a threshold, least slack first, and on a
quiet frame retests only those whose slack the focus's movement has used up (a handful when standing); a full scan
again when one changes, the focus has moved 16 m, a loaded chunk changed, or the config did. Still exact (simulated:
1,200 random moves, none missed). q186: same views as q185 vs 0f9a72d, profiled town stand and townwalk on bench-only
6dd676a.

## q186: 7798a1f's skip works at a stand; the townwalk needs a second look (q188 running)
Loads match exactly (forest 52.1-53.5 s and 3,024 chunks both arms, town 3,014, townwalk 3,024). Profiled loaded town
stand (bench-only 6dd676a): TerrainStreamingSystem **2.0 -> 0.6 ms** a frame; CollectWantedChunks under the listing's
floor (UnloadDistantChunks 0.31 and UpdateFarRing 0.28 are what's left). GPU vs main: forest -0.63, town -1.93,
townwalk +0.70 ms, all PASS. But the townwalk's 1% low read worse in all 3 rounds (8.4/8.5/7.4 vs 13.4/16.1/12.5 fps;
main thread 24.7/21.4/20.3 vs 18.5/18.3/20.2 ms; worst frame 136/181/472 vs 104/82/103 ms). I don't see a mechanism:
on the walk the scan's median is ~0 in both builds (chunks are mostly mid-build and the system returns early), and with
two arms job.sh's rotation runs F first every round, so the laptop's CPU dips could line up with it. q188: townwalk only,
5 rounds, three arms (7798a1f, main, and q185's 17e539b) so the order rotates. Not merged until that's clear.
q187 follows: bench-only 0d41aee times each step of FloraSystem.LateUpdate (1.5-2.6 ms self a frame in town).

## q188: the townwalk gap was run order; 7798a1f merged as #726 (9ec0f17)
Townwalk only, 5 rounds, three arms rotating. 1% low: main 11.8, 7798a1f 11.8, 17e539b 12.2 fps; CPU 30.8 / 31.0 /
30.84 ms; slow frames 160 / 164 / 163; GPU 22.54 / 23.22 / 23.0 ms (+0.68 / +0.46, PASS; main's own rounds span
21.8-23.2, and the change is main-thread only). Every arm had rounds at 9-10 fps and at 13-15 fps, so q186's three
straight bad F rounds were the slot F always ran in. **Merged #726** (squash of 17e539b + 7798a1f): a loaded stand
saves ~1.4 ms of main thread a frame. Bench note: with two arms, job.sh's rotation (rotate by one, reverse every other
round) gives the same order every round; fixing that once q187 is done.

## q187: FloraSystem.LateUpdate is its tile scan; a sixth fix, 265013a (q189 running)
Bench-only 0d41aee, main-thread ms a frame, median (loaded town stand / townwalk): Flora.Stream **1.61 / 1.80**,
FloraSystem.Draw 0.66 / 0.71, Upload - / 0.11, UpdateObstacles - / 0.04, ScaleRanges 0.03, the rest under 0.01.
Stream walks every layer's tiles (the drop test: ~4,600 shrub tiles out to the terrain edge) and its near and far squares
(the placing test: the shrubs' far square alone is ~81 x 81 tiles) every frame, a Dictionary lookup each.
**265013a** (b/perf-florastream): as #726 for the chunks. A layer whose Stream had nothing to do keeps its tests within
8 m of their thresholds, least slack first; while its tiles (a version), ranges and pixels per metre hold and nothing is
being placed, later frames retest only those whose slack the eye's movement has used up. Exact (simulated: 375 moves
over settled layers, none missed). q189: vs main 9ec0f17 at the loaded town stand, the townwalk and a forest stand from
spawn (the flora "after the load" times must match), 3 rounds High; profiled town and townwalk on bench-only 5b444db.
Bench: job.sh's rotation now alternates two arms (it reversed its own rotation every other round, so F always ran first).

## q189: the flora scan fix works; townwalk being rechecked (q190)
Loads match: flora "after the load" trees / shrubs / ground in at the same times both arms (forest ~15.5 / 16.6 / 11 s
after the load; town and townwalk likewise), all chunks in at the same times. Profiled (bench-only 5b444db):
FloraSystem.LateUpdate **2.47 -> 0.83 ms** a frame at the loaded town stand (Flora.Stream under the listing's floor),
**3.41 -> 1.84 ms** on the townwalk (Flora.Stream 1.80 -> 0.42). GPU vs main: forest -0.47, town -1.27 (1% low 20.5 vs
11.4 fps), townwalk +0.50 ms, all PASS. Townwalk CPU 33.0 vs 31.5 ms, but that is F's round 1 (CPU 35.4, and GPU 25.5:
the machine, which a main-thread change can't move); rounds 2-3 are 31.6 / 32.1 vs 31.8 / 31.4. q190: townwalk only,
6 rounds alternating, before merging.

## q190: 265013a FAILS the townwalk; not merged (q191 running)
6 rounds alternating: GPU +1.58 ms (FAIL), CPU 33.45 vs 31.25 ms. Four of F's six rounds have a run of 100-170 ms
frames (6-25 of them, ~5 s) at x 3260-3296, z -855..-845, 154-160 s in, near the walk's end; none of main's six rounds
has any there. Those frames are GPU-heavy as well (F's rounds with the run read 26-27 ms GPU against 23). So it is real,
and the change's. I haven't found the mechanism. Re-reading the code, one hole: tiles harvested in pass 0 came after that
frame's drop tests, so a layer could go quiet without drop tests for its newest tiles, and keep a far (trimmed) tile so
for up to 8 m after the eye came inside its Radius. b56add6 closes it (a layer that harvested isn't quiet that frame).
That hole delays re-placing; I don't see how it makes GPU-heavy frames, so q191 tests it directly: townwalk, 6 rounds,
b56add6 vs main vs 265013a (does the run repeat on 265013a and not b56add6?), then a profiled townwalk on bench-only
bf768a3 (b56add6 + flora markers).

## q191: the end-of-walk burst is a cave, on main too; b56add6 passes, 265013a fails again (q192 running)
Townwalk, 6 rounds, three arms rotating. Main now has the 100-170 ms run at x 3250-3300 in 5 of 6 rounds (q190: 0 of
6), b56add6 in 4, 265013a in 6. The profiled run (bench-only bf768a3) caught it: CaveSystem.Update 290 ms of main thread
in one frame, and CaveSystem's Mesh/Field/Column jobs and SurfaceGlow's scans dominate the spike frames; every run ends
at the same cave state (26 chunks, 6 meshed). The machine slid through the run: every arm's GPU went 23 -> 33 ms by round
6 (the GPU is cooled to 64 C before each run, so it's the CPU side), and two processes that aren't mine are busy
(SmartByteTelemetry, audiodg), which I've left alone. GPU vs main: b56add6 -0.65 PASS (CPU 38.2 vs 39.7 ms), 265013a
+1.57 FAIL. With 265013a failing twice and b56add6 passing once on a sliding machine, I'm not merging yet: q192
re-runs b56add6 vs main, 6 rounds alternating, after 20 min idle.
**Separate lead:** the cave near the townwalk's end (about 3270,-850) costs runs of 100-600 ms frames when the CPU is
slow: CaveSystem.Update on the main thread and its meshing jobs. Next on the lane after the flora fix settles.
Cave lead, more: the burst frames (100-200 ms) are under CaveSystem's own 250 ms slow-frame log; in q191's profile
they are the workers saturated (BuildChunkMeshJob 148 ms a spike frame vs 62 normally, CaveSystem:MeshJob 56 vs 0.6,
SurfaceGlow ScanJob + FarScanJob 109 vs 22) with main and render waiting. Separately, every run logs one "[caves] slow
frame" of 435-633 ms early in the load: "bat folk 278-349 ms, pools+glow 72-145 ms" (or "stream 340-630 ms"), a one-off
load stall in CaveSystem's first frames.

## q192: void, the laptop's Job 41 stalls in both arms (q193 queued)
Every b56add6 round and two of main's had a 25-132 s frame (B rounds 1 and 4 were also re-run after a stall), and three
games stalled outright and were killed. freezestall caught them: game at ~0 CPU, GPU 0%, window not responding, main
thread in `JobHandle.ScheduleBatchedJobsAndComplete` with every worker parked inside a Burst job, until its cdb attach
ended each one (hence the ~56 s). That is the stall of REPORTS 11-09 / 11-17, which comes and goes with the laptop's state
(the last boot was 11-20; Windows servicing, TiWorker, has been installing since ~20:45). Not the build: q190/q191 ran
the same two builds with no stalls. q193 (same job) waits for TiWorker to exit, then 10 min idle.
Cave load stall: the "bat folk" mark covers DrawBatFolk and DrawRooms (portals, wall details, room kit builds), and there
is one bat folk site, so building per site won't help. Bench-only a1b31c95 (bench/cavemarks) splits it; built after q193.

## q193: still the laptop's stalls; no verdict on b56add6 (q194 running)
TiWorker exited at 22:28. Two b56add6 rounds still had ~60 s stalls (left out), three games were re-run, and round 6 slid
(b56add6 CPU 43 ms, GPU 30.4; main 34.1 / 25.2). The table's +2.58 ms is 3 rounds against 4 with the slid round in it;
the paired clean rounds are 24.0 vs 22.4 and 21.9 vs 22.4. Not a pass and not a clear fail: b56add6 stays unmerged until
a clean machine (a fresh boot cleared these stalls before, q167). q194 builds bench-only a1b31c95 for the cave sub-marks
(log lines only, so stalls don't spoil it).

## q194: the cave load stall is spread over first-time draws, and it is inside the load (not playtime)
Bench-only a1b31c9 (bench/cavemarks), townwalk, 3 games. The one big cave frame (455 / 504 ms; 205 in game 1) splits as
bat folk mesh build 138-142, portals 75-113, wall details 60-72, surface glow 76-91, landmark pools 21-30 ms; room kits
0. Each is a first-call cost (the same steps take ~0-20 ms after), on Mono, so part of it is likely JIT. Wall details
also costs 31-104 ms on a few later frames (its per-frame build steps). All of these frames come before "world ready"
(island 10 s, terrain 35 s), so they lengthen the load by about half a second and aren't hitches in play. Parked: the
end-of-walk cave burst (in play, workers saturated) is the cave item that matters, and it needs a clean machine to bench.

## q195-q197 and v0.18.0 (released)
- **q195** (fresh boot): b56add6 vs main 9ec0f17, townwalk, 6 rounds, no stalls: GPU 25.02 vs 26.68 (-1.67 PASS), CPU
  34.3 vs 36.4, 1% low 9.1 vs 7.6. Merged as #727 (a1590221).
- **q196** gate, 5cfcda6 (#728, bundleVersion 0.18.0) vs v0.17.0 b7db1ed: 0 exceptions, 0 NaN in every game. Every
  5cfcda6 game hit a ~60 s Job 41 stall (none of b7db1ed's). b7db1ed's lower GPU (11-15 ms) isn't comparable: it baked
  its island (world ready 30 s later) and never logged "all chunks in", so it walked a less-loaded world; overall it is
  worse (avg 23.6 vs 27.9 fps, 1% low 1.9 vs 6.8, worst 535 vs 158 ms, 25-54 of the laptop's 0.5 s waits a game).
- **q197** (same-code check): 5cfcda6 vs b56add6, 2 rounds each, no stalls in either; +0.60 ms GPU PASS. So q196's stalls
  were the laptop's state in that hour, not the build.
- Release build 5cfcda6 (plain BuildPipeline player, product Punchy, no BenchmarkRoute), smoke clean at 3 caps.
  No island file shipped (no editor bake in batch mode): first start bakes ~68 s, later starts load it in ~1.3 s.
  **v0.18.0 published** (Latest, like v0.17.0): https://github.com/Skeleman/Punchy/releases/tag/v0.18.0

## q198-q202: glow cache, Burst camera, burst cause, creature gathers, contact cache
- **q198** surface glow cell cache (b/perf-glowcache): -0.45 ms GPU vs main (PASS), 1% low 7.8 -> 8.9 fps; glowcheck 0
  differing scans. Merged as #729 (37c0339).
- **q199** camera ground checks in Burst (b/perf-camera): -2.43 ms GPU (25.12 vs 27.55), CPU 37.85 -> 33.95, 1% low
  7.0 -> 8.7; shots frame the same as main and -oldcamera; 0 exceptions, 0 NaN. Merged as #730 (3f569c7).
- **q200** bench-only bench/burstmarkers (never merge): the walk's chunk bursts are ground-contact placement.
  Contacts.PlaceFine is 63 ms of worker time a frame (median; 1854 Place calls, ~34 us each, up to 726 ms in one chunk),
  of BuildChunkMeshJob's 73.5. Chunk.Lod2 41 ms median, Lod1 peaks 873 ms. One 815 ms frame is 715 ms of
  DXGI.WaitOnSwapChain (the GPU behind, not the CPU).
- **q201** gather split (-renderpasslog): CreatureRenderSystem's "anchors" slot is its gathers, and herds are all of it
  (0.7-1.6 ms a frame, spikes to 5 ms); every other gather < 0.25 ms. Its "cull" spikes (20-33 ms) are waits on
  saturated workers, not its own work.
- **q202** contact cache (b/perf-contactcache 45636ef) vs main 3f569c7, townwalk, 4 rounds: GPU 25.65 vs 27.18 (-1.53
  PASS; -oldcontacts 26.38), CPU 36.4 vs 37.3. contactcheck: 0 cells differ over 600 batches (1.8M cached cells used);
  0 exceptions, 0 NaN. BuildChunkMeshJob 73.5 -> 55.0 ms median a frame, longest single build 1077 -> 351 ms. The
  x 3250-3300 hitches are still there (C 52, N 67, O 43 over 4 games; noisy). Merged as #731 (50d7fc8).
- **q203** far herds' member loop in Burst (b/perf-creaturerender 03acf0a) vs main 3f569c7, townwalk, 4 rounds: GPU
  26.32 vs 26.23 (+0.10 PASS; -oldherds 24.95, same build: noise), CPU 36.0 vs 35.7. Herd gather median 1.51 -> 1.04 ms
  a frame, max 20.5 -> 13.9. -herdlog identical with and without -oldherds; 0 exceptions, 0 NaN. Merged as #732
  (1a6e491). q204 (all-thread dump of the walk's end slowdown, main 50d7fc8) running.

## q204/q205: the townwalk's end slowdown is the laptop's clock dip, not the game
Main 1a6e491, three profiled townwalks: 0, 19 and 18 hitches at x 3250-3300 (q204's one walk: 0). The slow games' CPU
is 40.6 ms against 32.9 in the clean one. BurstFrames (new dumper, every thread, last 80 frames) shows the slow stretch's
frames (60-130 ms) with every fixed-cost sample ~3x its normal time at once: Profiler.FlushMemoryCounters 4-15 ms (2.2
normally), FaunaDirector.Comfort 5 (0.6), CreatureRenderSystem 5-6 (1.7), RenderLoop.Draw on the render thread 17-24
(4.9). Nothing grows on its own, so it is the CPU's clock halving (the laptop's ~25 s dips every ~90 s under load), which
lands on the walk's busiest stretch about 2.5 minutes in. Not a game fix. The single long frames in it (q200's 815 ms)
are the GPU queue behind (DXGI.WaitOnSwapChain) in the same dip. Closed; benches should judge the walk by its
paired GPU means, not the burst hitch counts.

## q206: GPU by pass on main 1d40a7f (forest, town, river, High)
Measured GPU: forest 26.7, town 25.3, river 51.0 ms. Forest in RenderDoc (70.5 ms replay, ~2.6x): opaque 41.5 (SRP
batcher, mostly terrain, 22.6; indirect flora 18.9), depth-normal prepass 17.6 (terrain 10.0, flora 7.6), shadow map
3.0, transparent 2.5, low-res effect 2.3, SSAO 1.6. The dearest single draws are the near terrain chunks (27,648
indices: 6.1, 3.6, 1.7 ms replay), then the trees (19,785-index indirect, ~1 ms each). The PC renderer already runs
Forward+ with depth priming forced, so opaque shades only visible pixels: the terrain's cost is its per-pixel work.
Found: MicroDetailTriplanar's planes and its call site were ?: (both sides evaluated), so near flat ground ran all
three planes' noise (27 value noises a pixel). q207 benches them as real branches (same look by construction).

## q207: terrain micro-detail and puddles as real branches, merged (#734, 4d96c37)
TerrainSurface.shader's MicroDetailTriplanar planes, its call site and the puddle block were ?: or flattened ifs, so
every pixel ran all three planes' noise. Now [branch] ifs (no gradient ops inside), same maths. GPU, High, 4 rounds vs
main: forest 24.80 vs 26.32 (-1.52, lower every round), town 23.23 vs 25.10 (-1.88), river +0.12. Shots differ from main
less than main differs from itself (forest 1.90 vs 2.11, town 0.47 vs 0.87, river 8.0 vs 10.6). 0 exceptions, 0 NaN.

## q208: flora, cloth and cloud real branches: no gain, not merged
b/perf-shaderbranch 60425b0 (on 4d96c37): Flora.shader's built-material chain, wood and cloth choices, Library.hlsl's
hide or linen and Sky.hlsl's cloud density read as [branch] ifs. GPU vs main: town +0.35, bigtown +0.05, forest +0.30
(all within bar, none lower). Even main with -nofloradetail (no flora surface detail at all) only saves 0.45-0.88, so
the flora detail chain is not where the frame goes; the compiler was likely already branching most of it. Shot diffs
were large in town (S vs M mean 11-20) but the shots show the same surfaces under a different time of day and
townsfolk moved: the stop's clock, not the shader. 0 exceptions, 0 NaN. Branch kept on origin, not merged.
Remaining GPU leads (q206): the depth-normal prepass (~6.6 ms real in the forest: terrain 10.0, flora 7.6 replay) and
the near terrain chunks' per-pixel work.

## q209 and v0.19.0 (released)
Zach's go 11-28 ("Let's do the next release"). Version bump #735 (085aa8b). q209 gate, 085aa8b vs v0.18.0 5cfcda6, High,
3 rounds: townwalk GPU 21.67 vs 22.90 (-1.23 PASS), glide 26.10 vs 26.85 (-0.75 PASS); 0 exceptions, 0 NaN in every
game. Both arms had 30-100 s stalls (O 3 games, N 2): the laptop's state, as in q196/q197. Release build (plain
BuildPipeline, product Punchy, version 0.19.0) and solo smoke at 3 caps clean; no island file shipped (needs an editor
play). pack.py: 235 files, 56 MB, check line clean. No MP join run: nothing since v0.18.0 touches netcode.
**v0.19.0 published** (Latest): https://github.com/Skeleman/Punchy/releases/tag/v0.19.0

## q210: the flip-model swapchain isn't the present-wait stalls' cause
F = bench/noflip 6c1b666 (085aa8b with useFlipModelSwapchain 0: blit model, no frame-latency waitable) vs N = main
085aa8b, High, townwalk and glide, 4 rounds each. No long (5 s+) stalls in either arm: the laptop was in its clean state.
Frames of 0.35-0.55 s: F 7 (glide 3 + 4), N 2. So the blit model doesn't remove the half-second waits, and the frame-
latency waitable isn't what misses its signal. F also costs: median frame +1.1 / +1.6 ms, measured GPU +9.5 / +11.8 ms
(the blit's copy counted in). Not a fix; bench/noflip stays unmerged. The long stall stays a laptop present-path issue
(q161-q165): the check that matters is still whether Zach's PC ever freezes for about a minute.

## q211: the water's reflections by part: the sky ~5.5 ms, the march ~6.9 ms at the river
Main 085aa8b, High, 4 rounds. K = bench/watersky fa9db39 (the water's sky reflection a plain horizon-to-zenith gradient,
the most a sky cube map could save), X = main with -waterssr 0 (no screen-space march). GPU vs M:
river 51.62: K -5.48, X -6.92 (every round lower); lake 32.05: K -1.55, X -1.57. Both change the look (river shots
K vs M mean 8.6, X vs M 5.3). So the per-pixel sky (PunchySkyColor: gradient, sun glow, cirrus fbm, one-sample clouds,
halo) costs about as much as the march. It depends only on direction, the camera position (cloud and cirrus hits) and
globals, so a small cube map drawn from the camera keeps the look: b/perf-skycube 48aa5cd (SkyReflectionCube, one
128 face a frame, sampled in a real branch, -oldskyreflect for A/B). q212 benches it.

## q212/q213: the water's sky from a cube map, merged (#736, 0528050)
b/perf-skycube 48aa5cd: SkyReflectionCube draws PunchySkyColor(dir, false, true) into a 128 half-float cube, one face a
frame from the main camera; Water.shader samples it in a [branch] once ready; -oldskyreflect for A/B.
- The laptop was in its stalling state: every river game in both jobs had a ~60 s present-wait stall, so the tables
  left the river out. Paired same-build rounds (C cube vs O -oldskyreflect): q212 58.7/63.6, 57.0/65.5, 58.9/62.5,
  56.9/58.3; q213 50.3/57.9, 60.3/65.1, 62.3/67.2. Lower in 7 of 7, about -5 ms (q211's ceiling: -5.5).
- Lake -1.05 vs main (two clean rounds each); town -0.03 (no visible cost for the cube).
- Shots: river C vs M 9.6 against O vs M 10.4; town C vs M 12.5 is C's last game's 62 s stall moving the clock
  (images match). 0 exceptions, 0 NaN.
- The stall now hits every river game at 7-23 s into the stop: a reliable trigger, if the stall is worth another look.

## q214: the terrain's cave-mouth clip costs nothing measurable; no variant needed
Fresh boot (12-01), no stalls in any of 24 games. P = bench/noclip a84eb18 (TerrainCaveClip empty in every pass: the
most an unclipped variant could give), M = main 0528050, High, 4 rounds: forest -0.12, town -0.03, river -0.30 ms.
Depth priming already keeps the opaque pass's cost to visible pixels, and the prepass's terrain cost isn't early-Z
lost to the clip. Dropped; bench/noclip stays unmerged. Side note: main's river is 48.2 ms here against 51.6 in q211
before #736 (another day, so only a rough confirmation of the sky cube's gain).
What's left at the river (48 ms): the reflection march ~7 ms (a look decision for Zach: half-resolution march, or
Medium's water reflections defaulting lower), the water's other shading, and opaque terrain on the close rock face.

## q215/q216: the terrain shader's cost by part
bench/terrainparts bb13835 (main 0528050 + "-terrainoff <bits>", bench only): each arm turns one part of
TerrainSurface's forward pass off; A turns them all off; M has no flag. High, 3 rounds. q215's river leg hit the ~60 s
present-wait stall in 30 of 36 rounds (the laptop's stalling state came back for about three hours), so q216 ran the
river again: clean, no stalls.

| part off | river (M 47.8) | forest (M ~25.4) |
|---|---|---|
| all (A) | -13.5 | -4.3 |
| fine relief (MicroDetailTriplanar) | -4.0 | ~-1.5 (one clean round) |
| albedo patterns (grain, rime, strokes, beds, cracks, strata, shingle) | -2.0 | ~-0.6 to -1.2 |
| fall spray + seep wetness | -0.9 | noise |
| URP's PBR call (as Lambert) | -0.9 | noise |
| rock beds + slabs | -0.7 | noise |
| glow + real lights | -0.5 | noise |
| puddles, steep grain, stone surface, wide/cloud shadows, atmosphere | within +-0.4 | noise |

The parts sum to less than A (about -9.6 at the river): with everything off the compiler drops shared work too.
Fine relief costs what it does because MicroDetail took the slope by finite differences (three MicroHeights, nine value
noises a plane); the dirt grain ran all three triplanar planes' specks (27 hashes) whatever their weight.
Candidate b/perf-microrelief 2ef7da0: PunchyValueNoiseGrad (SkyCommon) gives value and gradient from one noise's four
hashes, so three noises a plane (Cave's mouth copy too, so the seam still matches), and the grain loop branches on the
plane's weight (> 0.02, as the relief). Bench: q217 (C vs main M, N = main again for the shots' noise floor).

## q217: fine relief and grain savings, merged (#737, d8d2cd08)
C = b/perf-microrelief 2ef7da0, M and N = main 0528050, High, 4 rounds, no stalls. GPU vs the mean of M and N: river
-2.05 (46.25 against 48.12/48.48), forest -1.19, town -1.14; every C round under every main round. Shots C vs M at the
noise floor (N vs M): river 9.38/9.22, forest 2.12/2.03, town 0.87/0.63 (townsfolk; matched by eye). 0 exc, 0 NaN.
Left in the terrain at the river: the other albedo patterns (~1-1.5), spray/seep and the PBR call (~0.9 each).

## Audits while the GPU is lent to Stabby (12-07, no benches)
- **Same-frame job waits:** 110 blocking waits in runtime scripts. 36 sit near a Schedule with no IsCompleted check.
  All are fine: Finish/End methods after an IsCompleted poll elsewhere, once-per-world builds (RiverBaking,
  RoadBaking, LandmarkBaking, Iceberg.Build, SaltTower.FindSpot, WeatherField's bake, CloudNoise), debug tools, or
  per-frame waits only behind an A/B or log flag (ColossusCollision.LogPushes, CreatureRenderSystem.OldCull).
  Stabby enforces this rule with a lint; Punchy keeps it by hand and currently holds it.
- **Stabby's choices vs Punchy's:**
  - Stabby already has the slope-from-noise fix (#737) and no triplanar planes (it uses 3D noise).
  - Its water reflects a sky gradient and marches 8 steps growing 1.8x, against Punchy's up to 28 growing 1.22x;
    the step count is the reflection look decision already with Zach.
  - Its opaque texture is downsampled 2x (Punchy's is full resolution: a look call for refraction, not benched).
  - Its grass is scattered per frame by a compute shader from the terrain triangles; Punchy's grass isn't a top
    cost, so it's not a lead.
  - Its octave fades use the pixel footprint (ddx/ddy), so grazing ground fades its fine octaves sooner, where
    Punchy's MicroFades uses distance only. That would be cheaper and shimmer less at a grazing view, but it is a look
    change (less fine detail on ground seen edge-on), so it's for Zach to decide.

## q218: fine relief faded by view angle (Stabby's footprint idea), 12-07: no saving, dropped

bench/grazefade 26213c4 (main d8d2cd08 + bench-only `-grazefade`): each fine-relief octave's on-screen size also counts
the stretch of a pixel across slanted ground, 1/cos(view, ground normal); G1 the square root of it, G2 all of it (what
Stabby's ddx footprint amounts to). River, High, 3 rounds; forest and town were not run (the laptop went back to Stabby).

| river | mean GPU | vs M |
|---|---|---|
| M | 48.37 | |
| G1 | 48.27 | -0.10 |
| G2 | 48.37 | +0.00 |
| N (= M) | 48.85 | +0.48 (the noise) |

Shots: G1 8.4 and G2 10.4 vs M, N 10.0 (all at the noise floor). 0 exceptions, 0 NaN. After #737 the fine relief is three
value-noise gradients a plane, each already behind its own fade branch, so fading more of it earlier buys nothing
measurable here. The river was where relief cost most (q216: -4.0 ms before #737), so forest and town aren't worth the
laptop time. Not proposed to Zach; the branch stays as a bench branch.
