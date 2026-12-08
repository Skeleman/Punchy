Shader "Punchy/Terrain Surface"
{
    Properties
    {
        _EmissionScale("Emission Scale", Float) = 1
    }

    SubShader
    {
        Tags { "RenderType" = "Opaque" "RenderPipeline" = "UniversalPipeline" "Queue" = "Geometry" }

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex Vert
            #pragma fragment Frag

            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _CLUSTER_LIGHT_LOOP
            #pragma multi_compile _ _LIGHT_LAYERS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH
            #pragma multi_compile_fragment _ _SCREEN_SPACE_OCCLUSION
            #pragma multi_compile_fragment _ _LIGHT_COOKIES
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Fog.hlsl"
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/RenderingLayers.hlsl"

            #pragma multi_compile_instancing
            #pragma instancing_options renderinglayer
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DOTS.hlsl"

            // Reflect the flat ambient colour (which WeatherSystem keeps in step with the sky) rather than the
            // environment cubemap, which is baked once and would show the wrong sky as weather changes.
            #define _ENVIRONMENTREFLECTIONS_OFF
            #include "TerrainSurface.hlsl"
            #if defined(_CLUSTER_LIGHT_LOOP)
                // Real lights go through PunchyRealLights below (one falloff with the glow), not URP's inverse square.
                #undef _ADDITIONAL_LIGHTS
            #endif
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Sky.hlsl"
            #include "Glow.hlsl"
            #include "WideShadow.hlsl"
            #include "RiverCurtains.hlsl"   // (R-21: rock beside a river fall is wet with spray)
            #define PUNCHY_SURFACE_GLOW_WORLD
            #define PUNCHY_SURFACE_REAL_LIGHTS
            #include "Surface.hlsl"
            #include "ScreenSize.hlsl"
            #include "SeepStreaks.hlsl"
            // x how much the ground under grass takes the blades' colour, y the grass radius (GroundDetailSystem).
            float4 _PunchyGrassTint;
            // The shared fine detail CaveSystem makes (rg a normal, b a height): grain on rock faces up close.
            TEXTURE2D(_PunchyCaveDetail);
            SAMPLER(sampler_PunchyCaveDetail);
            float _PunchyCaveDetailReady;
            #include "Materials/RockWall.hlsl"
            #include "Materials/Glint.hlsl"
            // Weather globals (WeatherSystem), for the far grass's gusts: wind direction (xz) and strength 0..1.
            float2 _PunchyWindDirection;
            half _PunchyWind;
            // Worms under the sand and snow (the animal session's CreatureBurrowSystem): x, y its age (0..1 over its
            // life), z, w the radius (m) of the worm that made it: positive a bump (the mound over a worm's head, or one
            // it left in its trail), negative a crater where one broke out of the ground or dived back in.
            float4 _PunchyBurrowers[32];
            int _PunchyBurrowerCount;
            // How far out the marks are drawn (GraphicsSettings: DetailRange(BurrowRange), the feeder's range too).
            float _PunchyBurrowRange;
            float _PunchyTerrainDetailFar;   // where the fine relief has faded out (TerrainStreamingSystem, by Detail distance)
            // R-6: reference pixels a metre spans 1 m from the camera, times Detail (TerrainStreamingSystem). Each fine-relief
            // octave fades by its own on-screen size from this. Negative: the old fixed fade at _PunchyTerrainDetailFar.
            float _PunchyTerrainDetailPpm;
            float _PunchyTerrainGraze;   // BENCH ONLY (bench/grazefade): 0 off, 1 sqrt of the slant stretch, 2 all of it
            // R-19 row 2: the steep rock's cost switches (SteepRockCost), all 0 by default = the full rock.
            // x 1: no beds and no slabs (grain only). y 1: one noise octave where the beds, their wander and the slabs
            // use two or more. z: reference pixels a 2.5 m slab must span before it shows (0: the default 2).
            float4 _PunchyRockCost;
            // Where the marks are, coarsely (CreatureBurrowSystem's MarkMask): a cell 1 where some mark reaches into it,
            // and (x, z of the map's corner, cells per metre, cells across).
            TEXTURE2D(_PunchyBurrowMask);
            float4 _PunchyBurrowMaskAt;

            // Whether any worm's mark reaches p (its cell in the mask): elsewhere, most of the ground, the loop is skipped.
            bool NearBurrowMark(float2 p)
            {
                int2 c = (int2)floor((p - _PunchyBurrowMaskAt.xy) * _PunchyBurrowMaskAt.z);
                return all(c >= 0) && all(c < (int)_PunchyBurrowMaskAt.w) && LOAD_TEXTURE2D(_PunchyBurrowMask, c).r > 0;
            }

            // Worms' marks on the ground at p: the mound over a burrowing worm's head and the trail of bumps it leaves
            // behind, each staying where it was raised and sinking away as it ages; where one breaks out or dives back
            // in, a crater with a raised rim, fading. Shading only (the returned tilt for the normal, and how much darker
            // the disturbed ground is): the ground itself doesn't move.
            float2 BurrowMarks(float2 p, out half darken)
            {
                float2 tilt = 0;
                darken = 0;
                for (int k = 0; k < _PunchyBurrowerCount; k++)
                {
                    float4 b = _PunchyBurrowers[k];
                    float radius = abs(b.w);
                    float2 rel = p - b.xz;
                    [branch] if (radius > 0 && dot(rel, rel) < radius * radius * 9)
                    {
                        if (b.w > 0)
                        {
                            // A bump: a soft hump (its slope tilts the normal outwards), sinking away late in its life.
                            float fade = saturate(1 - b.y * b.y);
                            float spread = radius * radius;
                            float bump = exp(-dot(rel, rel) / spread) * fade;
                            tilt += rel / spread * bump * radius * 1.6;
                            darken = max(darken, bump * 0.25);
                        }
                        else
                        {
                            // A crater: a pit and a raised rim round it, fading as it ages. The rim's outer slope faces
                            // out and its inner slope (the pit's wall) in, as a bump's normals do.
                            float fade = saturate(1 - b.y);
                            float r = length(rel);
                            float rimAt = radius * 1.6, rimWidth = radius * 0.5;
                            float rim = exp(-(r - rimAt) * (r - rimAt) / (rimWidth * rimWidth));
                            tilt += rel / max(r, 1e-3) * rim * (r - rimAt) / rimWidth * 2.0 * fade;
                            darken = max(darken, ((1 - smoothstep(radius * 0.6, rimAt, r)) * 0.6 + rim * 0.2) * fade);
                        }
                    }
                }
                return tilt;
            }

            // W-113 (item 16): the SaltFlat colossus's furrow behind its rolling salt ball (SaltCrystalRoll), drawn into
            // the ground the way the worms' marks are rather than as a mesh lying on it. The ball rolls round a circle,
            // so the furrow is an arc: x, z its centre, the circle's radius, the furrow's half width (0: none);
            // the ball's angle, its direction (+1 or -1), the arc behind it (radians), how deep (m); and two whole-turn
            // width waves (counts, phases), so it presses in wider and narrower at the same spots for every player.
            float4 _PunchySaltTrail;
            float4 _PunchySaltTrailRun;
            float4 _PunchySaltTrailWave;

            // The furrow's height across it (x: -1..1 edge to edge): a pressed-in floor between two raised lips.
            float SaltFurrowHeight(float x, float depth)
            {
                float ax = abs(x);
                float lip = (ax - 0.72) / 0.2;
                return depth * (0.65 * exp(-lip * lip) - (1 - smoothstep(0.3, 0.62, ax)));
            }

            // The furrow at p: its tilt for the normal, and how much of the dark dirt under the salt it shows.
            float2 SaltFurrow(float2 p, out half dirt)
            {
                dirt = 0;
                float2 tilt = 0;
                float2 rel = p - _PunchySaltTrail.xy;
                float r = length(rel);
                // (Only near the circle; then only along the arc behind the ball, 0 at the ball to 1 at the tail.)
                [branch] if (abs(r - _PunchySaltTrail.z) < _PunchySaltTrail.w * 1.6)
                {
                    float a = atan2(rel.y, rel.x);
                    float t = frac((_PunchySaltTrailRun.x - a) * _PunchySaltTrailRun.y / 6.2831853) * 6.2831853 / _PunchySaltTrailRun.z;
                    [branch] if (t < 1)
                    {
                        float w = _PunchySaltTrail.w * (1 + 0.15 * sin(_PunchySaltTrailWave.x * a + _PunchySaltTrailWave.z)
                                                          + 0.09 * sin(_PunchySaltTrailWave.y * a + _PunchySaltTrailWave.w));
                        float x = (r - _PunchySaltTrail.z) / w;
                        // The salt creeps back in towards the tail: shallower, then gone (soft at both ends, no hard cut).
                        float fade = (1 - 0.7 * t) * smoothstep(1, 0.8, t) * smoothstep(0, 0.02, t);
                        float depth = _PunchySaltTrailRun.w * fade;
                        const float e = 0.05;
                        float slope = (SaltFurrowHeight(x + e, depth) - SaltFurrowHeight(x - e, depth)) / (2 * e * w);
                        float ax = abs(x);
                        dirt = ((1 - smoothstep(0.3, 0.62, ax)) * 0.8 + exp(-(ax - 0.5) * (ax - 0.5) / 0.01) * 0.2) * (1 - pow(saturate(t), 0.8));
                        tilt = -rel / max(r, 1e-3) * slope * 1.6;
                    }
                }
                return tilt;
            }

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                half3  normalWS   : TEXCOORD1;
                half4  surface    : TEXCOORD2;
                half4  extra      : TEXCOORD3;
                half3  emission   : TEXCOORD4;
                half   fogFactor  : TEXCOORD5;
                half   bump       : TEXCOORD6;
                float  cave       : TEXCOORD7;
                half   strata     : TEXCOORD8;
                half2  paving     : TEXCOORD9;   // paving amount, flagstones (W-108)
                half2  hollow     : TEXCOORD10;  // hollow depth (m), porosity (item 22)
                half   cracks     : TEXCOORD11;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            // How much of each fine-relief octave (x 3 m, y 0.7 m, z 0.21 m) is left at this distance: each fades from 4 to
            // 2 reference pixels of its own wavelength (DetailPolicy.ScreenSize), before it could shimmer.
            float3 MicroFades(float distance, float detailFar, float stretch)
            {
                [branch] if (_PunchyTerrainDetailPpm < 0)
                {
                    half old = 1 - smoothstep(detailFar * 0.36, detailFar, distance);
                    return float3(0, old, old);
                }
                float ppm = _PunchyTerrainDetailPpm > 0 ? _PunchyTerrainDetailPpm : 935 * detailFar / 110;
                float3 pixels = float3(3.0, 0.7, 0.21) * ppm / max(distance * stretch, 0.01);
                return saturate((pixels - 2) / 2);
            }

            // Cobbles (W-34; rows of rounded boxes in W-09/W-10): rugged field stones, no grid. A jittered Voronoi on a
            // 0.42 m lattice with a size weight per stone (multiplicatively weighted, so the borders bow and stones
            // run from about 0.25 to 0.6 m), its input warped at two scales so the outlines wander. Each stone is a
            // dome that rises over 6-16 cm from its edge, with its own height, a lean and a lumpy top; between them,
            // gaps of varying width.
            uint CobbleHash(int2 c)
            {
                uint h = (uint)c.x * 73856093u ^ (uint)c.y * 19349663u;
                h = (h ^ (h >> 13)) * 1274126177u;
                return h ^ (h >> 16);
            }

            // Height of the paving at p in metres (0 in the gaps, up to about 4 cm on a stone); id = the stone's hash,
            // edge = distance into the stone (m, about; <= 0 in the gap).
            float CobbleHeight(float2 p, out uint id, out float edge)
            {
                float2 pw = p + (float2(PunchyValueNoise(p * 2.3), PunchyValueNoise(p * 2.3 + 7.7)) - 0.5) * 0.14
                              + (float2(PunchyValueNoise(p * 7.1 + 3.1), PunchyValueNoise(p * 7.1 + 9.4)) - 0.5) * 0.045;
                float2 q = pw / 0.42;
                float2 cell = floor(q);
                float2 f = q - cell;
                float d1 = 1e9, w1 = 1;
                float2 o1 = 0;
                float ds[9];
                id = 0;
                [unroll] for (int y = -1; y <= 1; y++)
                [unroll] for (int x = -1; x <= 1; x++)
                {
                    uint h = CobbleHash((int2)cell + int2(x, y));
                    float2 jit = float2(h & 1023u, (h >> 10) & 1023u) / 1023.0;
                    float w = 0.62 + ((h >> 20) & 255u) / 255.0 * 0.76;
                    float2 o = float2(x, y) + 0.15 + jit * 0.7 - f;
                    float d = length(o) / w;
                    ds[(y + 1) * 3 + x + 1] = d;
                    if (d < d1) { d1 = d; w1 = w; id = h; o1 = o; }
                }
                // Distance to the border as a smooth minimum over every neighbour (not just the second nearest), so
                // where two borders meet the corner is rounded off: pebbles, not tiles.
                float sum = 0;
                [unroll] for (int k = 0; k < 9; k++)
                    sum += ds[k] > d1 ? exp(-(ds[k] - d1) / 0.09) : 0;
                float border = -0.09 * log(max(sum, 1e-6));
                // Gap half-width 1.5-4 cm, wandering along the joints.
                float gap = 0.015 + PunchyValueNoise(p * 3.7 + 1.3) * 0.025;
                edge = border * 0.42 * 0.5 * w1 - gap;
                float rnd = ((id >> 8) & 255u) / 255.0;
                float dome = saturate(edge / (0.07 + rnd * 0.1));
                dome = sqrt(dome * (2 - dome));   // a rounded shoulder (a quarter circle) up from the gap
                float lean = dot(o1, float2(((id >> 3) & 15u) / 15.0 - 0.5, ((id >> 13) & 15u) / 15.0 - 0.5)) * 0.35;
                float lumps = (PunchyValueNoise(p * 9.0 + rnd * 31) - 0.5) * 0.35 + (PunchyValueNoise(p * 23.0) - 0.5) * 0.12;
                return 0.05 * dome * (0.6 + ((id >> 16) & 15u) / 15.0 * 0.6 + lean + lumps);
            }

            // The paving at p: x = the stone's shade (-0.5..0.5), y = gap share (1 = gap), zw = slope (dh/dx, dh/dz).
            // hue: a warm/cool tint per stone (-0.5..0.5); dome: 0 at a stone's rim to 1 on top (dark rims).
            // W-108 (#39): about one stone in thirty is missing (its hole shows the gap's earth and grass) and one in
            // fifteen has sunk (flatter, darker, a puddle of shade); sunk = 1 for those.
            float4 Cobbles(float2 p, out half hue, out half dome, out half sunk)
            {
                uint id; float edge;
                const float e = 0.015;
                float h = CobbleHeight(p, id, edge);
                uint idx, idz; float ex, ez;
                float hx = CobbleHeight(p + float2(e, 0), idx, ex);
                float hz = CobbleHeight(p + float2(0, e), idz, ez);
                uint tone = CobbleHash(int2((int)id, 91));   // (id's low bits also set the jitter)
                hue = (tone & 255u) / 255.0 - 0.5;
                dome = saturate(h / 0.03);
                float shade = ((tone >> 8) & 255u) / 255.0 - 0.5;
                float mortar = 1 - smoothstep(-0.004, 0.006, edge);
                uint fate = (tone >> 16) & 63u;
                float2 slope = float2(hx - h, hz - h) / e;
                sunk = fate >= 2u && fate < 6u ? 1 : 0;
                if (fate < 2u)
                {
                    mortar = 1;
                    slope *= 0.2;
                }
                slope *= 1 - 0.65 * sunk;
                return float4(shade, mortar, slope);
            }

            float CrackCells(float2 p, float lattice, out float2 dir, out uint id)
            {
                float2 q = p / lattice;
                float2 cell = floor(q);
                float2 f = q - cell;
                float d1 = 1e9, d2 = 1e9;
                float2 o1 = 0, o2 = 1;
                id = 0;
                [unroll] for (int y = -1; y <= 1; y++)
                [unroll] for (int x = -1; x <= 1; x++)
                {
                    uint h = CobbleHash((int2)cell + int2(x, y) + int2(517, 211));
                    float2 o = float2(x, y) + 0.1 + float2(h & 1023u, (h >> 10) & 1023u) / 1023.0 * 0.8 - f;
                    float d = dot(o, o);
                    if (d < d1) { d2 = d1; o2 = o1; d1 = d; o1 = o; id = h; }
                    else if (d < d2) { d2 = d; o2 = o; }
                }
                dir = normalize(o2 - o1 + 1e-5);
                return dot(0.5 * (o1 + o2), dir) * lattice;
            }

            // R-33 (#331): cracks narrower than a pixel (mpp) fade in cover rather than shimmer.
            float2 CrackPlates(float2 p, float mpp, half fadeBig, half fadeSmall, out half crack, out half rim, out half tone)
            {
                float2 pw = p + (float2(PunchyValueNoise(p * 1.7), PunchyValueNoise(p * 1.7 + 5.3)) - 0.5) * 0.16
                              + (float2(PunchyValueNoise(p * 6.3 + 2.1), PunchyValueNoise(p * 6.3 + 8.8)) - 0.5) * 0.04;
                float2 dir; uint id;
                float e = CrackCells(pw, 0.9, dir, id);
                float w = 0.012 + PunchyValueNoise(p * 2.9 + 4.4) * 0.022;
                crack = saturate((w - e) / mpp + 0.5) * min(1, 2 * w / mpp) * fadeBig;
                float curl = exp(-max(e - w, 0) / 0.09);
                float lift = 0.012 + ((id >> 20) & 255u) / 255.0 * 0.01;
                float2 slope = dir * (lift / 0.09) * curl * (e > w) * fadeBig;
                rim = curl * (e > w) * fadeBig;
                tone = ((id >> 12) & 255u) / 255.0;
                [branch] if (fadeSmall > 0.001 && ((id >> 4) & 15u) < 8u)
                {
                    float2 dir2; uint id2;
                    float e2 = CrackCells(pw, 0.32, dir2, id2);
                    float w2 = 0.004 + PunchyValueNoise(p * 7.7) * 0.006;
                    crack = max(crack, saturate((w2 - e2) / mpp + 0.5) * min(1, 2 * w2 / mpp) * fadeSmall * 0.75);
                    float curl2 = exp(-max(e2 - w2, 0) / 0.05) * (e2 > w2) * (e > w) * fadeSmall;
                    slope += dir2 * (0.005 / 0.05) * curl2;
                    rim = max(rim, curl2 * 0.6);
                    tone = lerp(tone, ((id2 >> 12) & 255u) / 255.0, 0.4);
                }
                return slope;
            }

            // -0.5..0.5 per cell of p.
            half Grain(float2 p)
            {
                return PunchyCellHash(p);
            }

            half2 Specks(float2 g, float scale, float offset, half rarity)
            {
                float2 gt = float2(g.x * 0.866 - g.y * 0.5, g.x * 0.5 + g.y * 0.866) * scale + offset;
                float2 sc = floor(gt);
                half pick = Grain(sc + 5);
                half r = 0.18 + Grain(sc + 13) * 0.14;
                half speck = (1 - smoothstep(r, r + 0.1, length(gt - sc - 0.5 - Grain(sc + 9) * 0.3))) * (abs(pick) > rarity) * sign(pick);
                return half2(speck, Grain(gt));
            }

            // Grass ground's blade strokes: a turned, staggered lattice of short streaks (size: across, along), each its own tone.
            half BladeStrokes(float2 p, float angle, float2 size)
            {
                float sn, cs;
                sincos(angle, sn, cs);
                float2 q = float2(cs * p.x - sn * p.y, sn * p.x + cs * p.y) / size;
                q.y += Grain(float2(floor(q.x), 3)) + 0.5;
                float2 cell = floor(q), f = q - cell;
                half mid = 0.5 + Grain(cell + 7) * 0.5;
                half across = 1 - smoothstep(0.12, 0.28, abs(f.x - mid));
                half along = smoothstep(0, 0.25, f.y) * (1 - smoothstep(0.7, 1, f.y));
                return Grain(cell) * across * along;
            }

            // Raindrop rings on puddles: Water.shader's RainRipples (a ring per jittered cell at a random phase), so
            // puddles and rivers ripple alike in the rain.
            float2 PuddleRings(float2 p, float t)
            {
                float2 slope = 0;
                [unroll]
                for (int layer = 0; layer < 2; layer++)
                {
                    float2 q = p * 1.7 + layer * 7.31;
                    float2 cell = floor(q);
                    float2 centre = float2(PunchyHash(cell + 3.1 + layer), PunchyHash(cell + 5.7 + layer)) * 0.5 + 0.25;
                    float2 d = frac(q) - centre;
                    float r = length(d);
                    float phase = frac(t * 0.9 + PunchyHash(cell + 11.3 * layer));
                    float wave = sin((r - phase * 0.45) * 45) * (1 - phase) * smoothstep(0.45, 0, r) *
                                 smoothstep(0.12, 0, abs(r - phase * 0.45));
                    slope += d / max(r, 1e-3) * wave;
                }
                return slope;
            }

            // Fine relief: a three-octave height noise (swells ~3 m, clods ~0.7 m, grain ~0.2 m), each weighted by how much
            // of it is left at this distance (w: x 3 m, y 0.7 m, z 0.21 m), centred on 0. An octave that has faded out
            // costs nothing. The 3 m octave is taller in the slope (s) than in the colour, so far ground keeps its relief
            // without blotching.
            // Each octave's slope comes with its value from the same four hashes (it used to be finite differences 4 cm
            // apart: three heights, so nine noises, for one).
            float3 MicroDetail(float2 p, float3 w)   // xy = slope (dh/dx, dh/dz), z = height (0.5 = level)
            {
                float h = 0, swell = 0;
                float2 slope = 0, swellSlope = 0;
                [branch] if (w.x > 0.001)
                {
                    float3 n = PunchyValueNoiseGrad(p / 3.0 + 41.7);
                    swell = (n.x - 0.5) * w.x;
                    swellSlope = n.yz * (w.x / 3.0);
                }
                [branch] if (w.y > 0.001)
                {
                    float3 n = PunchyValueNoiseGrad(p / 0.7);
                    h += (n.x - 0.5) * 0.6 * w.y;
                    slope += n.yz * (0.6 * w.y / 0.7);
                }
                [branch] if (w.z > 0.001)
                {
                    float3 n = PunchyValueNoiseGrad(p / 0.21 + 17.3);
                    h += (n.x - 0.5) * 0.4 * w.z;
                    slope += n.yz * (0.4 * w.z / 0.21);
                }
                return float3(slope + swellSlope * 1.6, 0.5 + h + swell * 0.4);
            }

            float3 TriplanarWeights(float3 n)   // x: zy plane, y: xz, z: xy
            {
                float3 w = pow(abs(n), 4);
                return w / (w.x + w.y + w.z);
            }

            // Bank slopes: each plane's relief only where it faces, so a slope gets grain, not top-down streaks.
            float3 MicroDetailTriplanar(float3 pos, float3 tw, float3 w, out float3 slopeWS)
            {
                // (Real branches: a ?: evaluates both sides, so every plane's noise ran on flat ground too.)
                float3 mt = float3(0, 0, 0.5), mx = float3(0, 0, 0.5), mz = float3(0, 0, 0.5);
                [branch] if (tw.y > 0.02) mt = MicroDetail(pos.xz, w);
                [branch] if (tw.x > 0.02) mx = MicroDetail(pos.zy, w);
                [branch] if (tw.z > 0.02) mz = MicroDetail(pos.xy, w);
                slopeWS = float3(mt.x, 0, mt.y) * tw.y + float3(0, mx.y, mx.x) * tw.x + float3(mz.x, mz.y, 0) * tw.z;
                return mt * tw.y + mx * tw.x + mz * tw.z;
            }

            Varyings Vert(TerrainAttributes input)
            {
                Varyings o = (Varyings)0;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, o);

                VertexPositionInputs pos = GetVertexPositionInputs(TerrainPositionOS(input));
                o.positionCS = pos.positionCS;
                o.positionWS = pos.positionWS;
                o.normalWS = TransformObjectToWorldNormal(input.normalOS);
                o.surface = input.surface;
                o.extra = input.extra;
                o.emission = input.emission.rgb;
                o.fogFactor = ComputeFogFactor(pos.positionCS.z);
                o.bump = input.morph.z;
                o.cave = input.morph.w;
                o.strata = max(input.strata.x, 0);
                o.cracks = max(-input.strata.x, 0);
                o.paving = input.strata.yw;
                o.hollow = half2(TerrainHollow(input), input.soak.x);
                return o;
            }

            half4 Frag(Varyings input) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(input);
                TerrainCaveClip(input.cave);

                float distance = length(input.positionWS - GetCameraPositionWS());
                // The fixed-metre detail fades below were tuned at the reference view (Medium, 60 degrees, 1080 lines); they
                // read this, so they keep the same on-screen size in any other view (rule 20, ScreenSize.hlsl).
                float refDistance = PunchyReferenceDistance(distance);
                half3 normalWS = NormalizeNormalPerPixel(input.normalWS);
                float2 p = input.positionWS.xz;
                half burrowDarken = 0;
                // (Worms' marks only out to _PunchyBurrowRange, as far as the feeder sends them, and only in the mask's
                // cells a mark reaches into: the rest of the terrain skips the loop.)
                [branch] if (_PunchyBurrowerCount > 0 && distance < _PunchyBurrowRange && NearBurrowMark(p))
                {
                    float2 burrowTilt = BurrowMarks(p, burrowDarken);
                    normalWS = normalize(normalWS + half3(burrowTilt.x, 0, burrowTilt.y));
                }
                // (The salt ball's furrow, W-113: only near its circle, out to the marks' range.)
                half saltDirt = 0;
                [branch] if (_PunchySaltTrail.w > 0 && distance < _PunchyBurrowRange * 1.5)
                {
                    float2 furrowTilt = SaltFurrow(p, saltDirt);
                    normalWS = normalize(normalWS + half3(furrowTilt.x, 0, furrowTilt.y));
                }

                // Fine relief, skipped on skirts. R-6: each octave fades by its own on-screen size (MicroFades), so the
                // clods carry on to about 300 m and a 3 m swell to about 1.4 km at Detail 1; detailFade (the old fixed
                // range, W-101: 110 m at Detail 1) still bounds the sand grains below.
                float detailFar = _PunchyTerrainDetailFar > 0 ? _PunchyTerrainDetailFar : 70;
                // Dark smooth bare ground (bank mud, silt, peat) has too little bump to carry any relief, so it reads flat.
                half mudLike = (1 - smoothstep(0.45, 0.6, input.bump)) * (1 - smoothstep(0.24, 0.34, dot(input.surface.rgb, half3(0.3, 0.5, 0.2)))) * (1 - input.extra.y);
                half detailMask = max(input.bump, 0.75 * mudLike) * (input.extra.w <= 0.01);
                half detailFade = (1 - smoothstep(detailFar * 0.36, detailFar, distance)) * detailMask;
                // BENCH: a slanted view stretches a pixel's footprint along the ground by 1 / cos(view, normal).
                float slant = 1 / max(abs(dot(normalize(input.normalWS), normalize(GetCameraPositionWS() - input.positionWS))), 0.05);
                float stretch = _PunchyTerrainGraze > 1.5 ? slant : (_PunchyTerrainGraze > 0.5 ? sqrt(slant) : 1);
                float3 octaves = MicroFades(distance, detailFar, stretch) * detailMask;
                // R-19 (#281): steep faces, over about 45 degrees by the mesh's own normal (so fine relief can't speckle
                // it), blend from 40 to 55 degrees to layered rock (below). The top-down relief and grain would only
                // smear down a face as streaks, so they give way to it.
                half rockFace = (1 - smoothstep(0.574, 0.766, normalize(input.normalWS).y)) * (input.extra.w <= 0.01);
                octaves *= 1 - rockFace;
                detailFade *= 1 - rockFace;
                float3 triW = TriplanarWeights(normalize(input.normalWS));
                float3 microSlope = 0;
                float3 micro = float3(0, 0, 0.5);
                [branch] if (max(octaves.x, max(octaves.y, octaves.z)) > 0.001)
                    micro = MicroDetailTriplanar(input.positionWS, triW, octaves, microSlope);

                // Rain: flat ground collects puddles (dark, mirror-smooth, no relief); elsewhere wet ground just
                // darkens and gets a soft sheen. Grass and snow don't glaze. Far away the sheen fades, since at
                // that distance it would only read as a bright smear.
                half wet = PunchyWetnessAt(p).r * (1 - saturate(input.extra.z * 2));
                // Shores: ground just above the water stays wet, a dark band with an uneven upper edge. The mesh
                // stores it as a negative skirt drop (surface vertices leave that channel 0; skirts are positive).
                half shore = 0;
                [branch] if (input.extra.w < -0.001)
                {
                    // W-166: a crisp, ragged top edge between about 0.3 and 0.8 m above the water.
                    half shoreEdge = 0.69 + (PunchyValueNoise(p * 0.13 + 2.9) - 0.5) * 0.35 + (PunchyValueNoise(p * 0.8) - 0.5) * 0.25
                                   + (PunchyValueNoise(p * 3.1 + 7.7) - 0.5) * 0.12;
                    shore = smoothstep(shoreEdge - 0.05, shoreEdge + 0.05, saturate(-input.extra.w)) * (1 - saturate(input.extra.z * 2));
                }
                shore = max(shore, PunchyFallWet(input.positionWS) * (1 - saturate(input.extra.z * 2)));   // (R-21: fall spray)
                half seepMoss;
                half3 seepMossColor;
                half seep = PunchySeepWet(input.positionWS, seepMoss, seepMossColor) * (1 - saturate(input.extra.z * 2));
                // Item 22: only level ground pools (under about 10 degrees; the vertex normal, so fine relief can't
                // tilt a flat into a slope or a slope into a flat).
                half flatness = smoothstep(0.975, 0.99, normalize(input.normalWS).y);
                half puddleNoise = PunchyValueNoise(p / 2.3) * 0.65 + PunchyValueNoise(p / 0.9 + 5.1) * 0.35;
                // W-98: puddles gather in the dips (the mesh's hollow depth: how far below the ground round it, and
                // only where it rises on every side), the noise cutting them into separate pools with crisp edges (a
                // dip that glazes over whole reads as dark ground, not water), spreading as the rain goes on; none on
                // open flats. Item 22: porous ground (sand) soaks the rain up: its dips need far more to pool (only
                // the deepest, wettest spots, looking as anywhere else when they do), and it barely glazes, just
                // darkening (below).
                half porosity = input.hollow.y;
                half dip = smoothstep(0.0, 0.08, input.hollow.x) * (1 - 0.65 * porosity);
                half puddle = smoothstep(0.82, 0.9, dip * 0.4 + puddleNoise * 0.6 + wet * 0.15) * flatness * smoothstep(0.1, 0.3, wet)
                            * (1 - 0.6 * input.extra.y);   // grass pokes through, but meadow dips still pool
                // W-169: a pool (the 2.3 m noise) fades as it shrinks from 4 to 2 reference pixels (DetailPolicy.ScreenSize),
                // before it could sparkle; the hollow itself already morphs away before any chunk that lacks it.
                {
                    float ppm = _PunchyTerrainDetailPpm > 0 ? _PunchyTerrainDetailPpm : 935 * detailFar / 110;
                    puddle *= saturate((2.3 * ppm / max(distance, 0.01) - 2) / 2);
                }
                half sheen = max(wet * (1 - 0.85 * porosity), max(shore, seep)) * (1 - 0.8 * input.extra.y) * (1 - smoothstep(120, 450, refDistance));

                half relief = 0.2 * (1 - puddle);   // (the octaves' fades are already in micro)
                // Stronger or uncapped, the summed octaves tilt away from the sun into sky-lit spots on wet banks (#666).
                half3 tilt = (half3)microSlope * relief;
                normalWS = normalize(normalWS - tilt * rsqrt(1 + dot(tilt, tilt) * 16));
                half cobbleFade = smoothstep(0.3, 0.55, input.paving.x) * (1 - smoothstep(30, 80, refDistance));
                // W-108: paving above 1 is wear (SettlementSampling.Ground: the ruts down a cobbled road), and paving
                // a little under 1 (a road's verge, the fade at a town's edge) lets the grass in between the stones.
                half wear = saturate(input.paving.x - 1);
                half sparse = 1 - smoothstep(0.6, 1, input.paving.x);
                // W-108 (#39): a town's square is laid with big flagstones (the same stones at twice the size, flatter),
                // with a hard line where they meet the kerb.
                half slab = step(0.5, input.paving.y);
                float4 cb = float4(0, 0, 0, 0);
                half cbHue = 0, cbDome = 1, cbSunk = 0;
                [branch] if (cobbleFade > 0.001)
                {
                    cb = Cobbles(p * (1 - 0.5 * slab), cbHue, cbDome, cbSunk);
                    cb.zw *= 1 - 0.4 * slab;
                    cbDome = lerp(cbDome, sqrt(cbDome), slab);   // broad flat tops, only their edges darken
                    normalWS = normalize(normalWS - half3(cb.z, 0, cb.w) * cobbleFade * (1 - puddle * 0.7) * (1 - 0.6 * wear));
                }
                half crackLine = 0, crackRim = 0, crackTone = 0, crackOn = 0;
                {
                    float ppmC = _PunchyTerrainDetailPpm > 0 ? _PunchyTerrainDetailPpm : 935 * detailFar / 110;
                    float pixelsC = ppmC / max(distance, 0.01);
                    crackOn = input.cracks * (input.extra.w <= 0.01) * (1 - rockFace) * (1 - puddle);
                    half fadeBig = saturate((0.9 * pixelsC - 4) / 4);
                    [branch] if (crackOn > 0.01 && fadeBig > 0.001)
                    {
                        float2 crackSlope = CrackPlates(p, 1 / pixelsC, fadeBig, saturate((0.32 * pixelsC - 4) / 4), crackLine, crackRim, crackTone);
                        normalWS = normalize(normalWS - half3(crackSlope.x, 0, crackSlope.y) * crackOn);
                    }
                }
                // Cliffs carry the same grain as cave walls.
                half rockShade = 1;
                float pxmR = (_PunchyTerrainDetailPpm > 0 ? _PunchyTerrainDetailPpm : 935 * detailFar / 110) / max(distance, 0.01);
                half steep = (1 - smoothstep(0.55, 0.8, normalWS.y)) * smoothstep(10.4, 23.4, pxmR) * (input.extra.w <= 0.01);
                steep *= 1 - rockFace;   // (R-19's rock carries its own grain)
                // W-112: ground round a mouth takes the grain the cave walls carry there, so neither side turns smooth.
                half mouth = (1 - smoothstep(1.5, 8, input.cave)) * smoothstep(15.6, 31.2, pxmR);
                steep = max(steep, mouth * 0.7);
                if (steep > 0.01 && _PunchyCaveDetailReady > 0)
                {
                    // One scale (Cave.shader's groundGrainScale): one that varies over the ground smears far from the origin.
                    float3 q = input.positionWS * 0.6;
                    float3 tw = TriplanarWeights(normalWS);
                    half4 rd = SAMPLE_TEXTURE2D(_PunchyCaveDetail, sampler_PunchyCaveDetail, q.zy) * tw.x
                             + SAMPLE_TEXTURE2D(_PunchyCaveDetail, sampler_PunchyCaveDetail, q.xz) * tw.y
                             + SAMPLE_TEXTURE2D(_PunchyCaveDetail, sampler_PunchyCaveDetail, q.xy) * tw.z;
                    half2 rb = (rd.rg - 0.5) * 0.8 * steep;
                    normalWS = normalize(normalWS + float3(0, rb.x, rb.y) * tw.x + float3(rb.x, 0, rb.y) * tw.y + float3(rb.x, rb.y, 0) * tw.z);
                    rockShade = 1 + (rd.b - 0.5) * 0.6 * steep;
                }
                // R-19: steep rock from the one rock wall (Materials/RockWall.hlsl, W-162), its surface the shared stone (R-34 row 2).
                half rockBand = 0, rockBlock = 0, rockLedge = 0;
                [branch] if (rockFace > 0.001)
                {
                    float ppm = _PunchyTerrainDetailPpm > 0 ? _PunchyTerrainDetailPpm : 935 * detailFar / 110;
                    float pxm = ppm / max(distance, 0.01);
                    bool rockNoise = _PunchyRockCost.x < 0.5, rockTwo = _PunchyRockCost.y < 0.5;
                    // Row 2's cost switches: no beds (and no slabs) at all, or the thick set and one slab read only.
                    [branch] if (rockNoise)
                    {
                        float3 rockN = normalWS;
                        float wy;
                        PunchyRockBeds(p, input.positionWS.y, 1, pxm, rockTwo, rockFace, rockN, rockBand, rockLedge, wy);
                        normalWS = rockN;
                        rockBlock = PunchyRockSlabs(input.positionWS.xz, wy, pxm, rockTwo, _PunchyRockCost.z > 0 ? _PunchyRockCost.z : 2);
                    }
                }

                InputData inputData = (InputData)0;
                inputData.positionWS = input.positionWS;
                inputData.positionCS = input.positionCS;
                inputData.normalWS = normalWS;
                inputData.viewDirectionWS = GetWorldSpaceNormalizeViewDir(input.positionWS);
                // Skirts take their shadowing from the surface edge they hang from.
                PunchySurface ps = PunchySurfaceAt(input.positionWS, normalWS);
                ps.caveAir = 0; // the ground outside, seen through a mouth, keeps its own colour
                ps.shadowPositionWS = input.positionWS + float3(0, max(input.extra.w, 0), 0);
                ps.positionCS = input.positionCS;
                PunchyLit lit = PunchySurfaceLight(ps);
                inputData.shadowCoord = TransformWorldToShadowCoord(ps.shadowPositionWS);
                inputData.fogCoord = InitializeInputDataFog(float4(input.positionWS, 1.0), input.fogFactor);
                inputData.bakedGI = lit.ambient;
                // Glowing plants and molten pools nearby light the ground round them.
                inputData.bakedGI += lit.glow + lit.lights;
                inputData.normalizedScreenSpaceUV = GetNormalizedScreenSpaceUV(input.positionCS);
                inputData.shadowMask = half4(1, 1, 1, 1);

                SurfaceData surface = (SurfaceData)0;
                half3 albedo = input.surface.rgb * (1 + (micro.z - 0.5) * 0.5);   // grain in the colour too (faded in micro)
                // Glacier ice (smooth, blue, snowless) carries rime instead of the dirt grain.
                half frost = smoothstep(0.4, 0.55, input.surface.a) * smoothstep(0.1, 0.2, input.surface.b - input.surface.r) * (1 - smoothstep(0.35, 0.5, input.bump))
                           * (1 - saturate(input.extra.z * 4)) * (input.extra.w <= 0.01) * (1 - rockFace);
                // R-31: bare ground is speckled and grassy ground streaked, so the two differ by more than colour; every
                // pattern fades from 4 to 2 pixels of its own size (DetailPolicy.ScreenSize) to the same average tone.
                half bare = detailMask * (1 - rockFace) * (1 - input.extra.y) * (1 - saturate(input.extra.z * 4));
                half grainFine = saturate(pxmR / 37 * 0.5 - 1), grainCoarse = saturate(pxmR / 15 * 0.5 - 1), grainClod = saturate(pxmR / 4 * 0.5 - 1);
                [branch] if (bare * grainClod > 0.001)
                {
                    float2 gq[3] = { input.positionWS.zy, p, input.positionWS.xy };
                    half grain = 0;
                    // (Only the planes the ground faces, as MicroDetailTriplanar: on level ground that is one of the three.)
                    [unroll] for (int gi = 0; gi < 3; gi++)
                    {
                        [branch] if (triW[gi] > 0.02)
                        {
                            float2 g = gq[gi];
                            half2 fine = Specks(g, 15, 11.3, 0.38), clod = Specks(g, 4, 2.9, 0.22);
                            grain += (Grain(g * 37) * 0.6 * grainFine + (fine.y * 0.4 + fine.x * 0.6) * grainCoarse + clod.x * 1.4 * grainClod) * triW[gi];
                        }
                    }
                    albedo *= 1 + grain * 0.5 * bare * (1 - frost);
                }
                half frostGlint = 0;
                half rimeFine = saturate(pxmR / 60 * 0.5 - 1), rimeMid = saturate(pxmR / 16 * 0.5 - 1), rimeCoarse = saturate(pxmR * 0.03 * 0.5 - 1), rimePatch = saturate(pxmR * 0.8 * 0.5 - 1);
                [branch] if (frost * rimePatch > 0.001)
                {
                    float2 rp = p + (float2(PunchyValueNoise(p * 2.3), PunchyValueNoise(p * 2.3 + 4.1)) - 0.5) * 0.3;   // warped, so the crystals don't line up
                    half crystal = max(Specks(rp, 14, 8.1, 0.4).x, 0) - 0.02;   // bright only, less its mean cover
                    half rime = (PunchyValueNoise(p * 60) - 0.5) * 0.4 * rimeFine + (PunchyValueNoise(p * 16 + 3.3) - 0.5) * 0.25 * rimeMid + crystal * 0.5 * rimeCoarse + (PunchyValueNoise(p * 1.3 + 2.9) - 0.5) * 0.25 * rimePatch;
                    albedo *= 1 + rime * frost;
                    frostGlint = PunchyGlint(p * 12, float4(1.3, 3.1, 5.3, 7.7), 1.2, 0, half2(0.06, 0.14), 0.04, normalWS, inputData.viewDirectionWS, lit.sun.direction)
                               * frost * saturate(pxmR * 0.05 * 0.5 - 1);
                }
                half grassy = input.extra.y * (input.extra.w <= 0.01) * (1 - rockFace) * triW.y;
                half strokeFine = saturate(pxmR * 0.03 * 0.5 - 1), strokeCoarse = saturate(pxmR * 0.07 * 0.5 - 1);
                [branch] if (grassy * strokeCoarse > 0.001)
                {
                    float2 sp = p + (float2(PunchyValueNoise(p * 1.7), PunchyValueNoise(p * 1.7 + 5.3)) - 0.5) * 0.35;   // bent, not combed
                    half strokes = BladeStrokes(sp, 0.45, float2(0.03, 0.1)) * strokeFine + BladeStrokes(sp + 3.1, -0.9, float2(0.06, 0.18)) * strokeCoarse;
                    albedo *= 1 + strokes * 0.45 * grassy * half3(1.1, 1, 0.7);
                }
                half snowy = smoothstep(0.08, 0.4, input.extra.z) * (input.extra.w <= 0.01) * (1 - rockFace) * triW.y;
                half rippleOn = saturate(pxmR * 0.12 * 0.5 - 1), sastrugiOn = saturate(pxmR * 1.3 * 0.5 - 1), glitterOn = saturate(pxmR * 0.083 * 0.5 - 1);
                half glitter = 0;
                [branch] if (snowy * sastrugiOn > 0.001)
                {
                    float2 across = float2(0.8, 0.6);
                    float2 wp = float2(dot(p, across), dot(p, float2(-0.6, 0.8)));
                    float bend = PunchyValueNoise(wp * float2(0.12, 0.35)) * 4 + PunchyValueNoise(wp * float2(0.5, 1.4) + 7.7) * 0.6;
                    float u = wp.x / 1.3 + bend;
                    half saw = frac(u), sawAhead = frac(u + 0.03);
                    half crest = smoothstep(0, 0.15, saw) * (1 - saw), crestAhead = smoothstep(0, 0.15, sawAhead) * (1 - sawAhead);
                    half patchy = smoothstep(0.3, 0.6, PunchyValueNoise(wp * float2(0.2, 0.08) + 3.1));
                    half sas = (crest - 0.44) * sastrugiOn * patchy * 1.4;
                    float v = wp.x / 0.12 + bend * 3 + PunchyValueNoise(wp * float2(2, 6)) * 2;
                    half rip = sin(v * 6.2832) * rippleOn;
                    half slope = (crestAhead - crest) / 0.039 * 0.1 * sastrugiOn * patchy + cos(v * 6.2832) * 0.26 * rippleOn;
                    half hollow = saturate(PunchyValueNoise(p * 0.18) * 1.6 - 0.3) - 0.5 - sas * 0.6;
                    albedo *= 1 + ((rip * 0.04 + sas * 0.12) + hollow * half3(-0.12, -0.07, 0.04)) * snowy;
                    normalWS = normalize(normalWS - float3(across.x, 0, across.y) * slope * snowy);
                    inputData.normalWS = normalWS;
                    [branch] if (glitterOn > 0.001)
                    {
                        glitter = PunchyGlint(p * 12, float4(0, 1.7, 4.1, 8.3), half3(1.6, 0, 1.6), 0.5, half2(0.08, 0.2), 1, normalWS, inputData.viewDirectionWS, lit.sun.direction)
                                * glitterOn * snowy;
                    }
                }
                // W-166: stony river beds (RiverBed's rough bump under water) lie in cobbles with a few big stones.
                half bedStony = smoothstep(0.55, 0.85, input.bump) * (-input.extra.w > 0.999) * (1 - rockFace) * (1 - saturate(input.extra.y * 2));
                [branch] if (bedStony > 0.001)
                {
                    float bedFoot = 1 / max(pxmR, 1e-3);
                    const float2x2 bedTurn = float2x2(0.8, -0.6, 0.6, 0.8);
                    float2 toMid, bedCell;
                    float bedEdge = PunchyStoneRubble(mul(bedTurn, p) * 0.9, 3.7, toMid, bedCell) / 0.9;
                    half cobbleOn = bedStony * smoothstep(1.5, 4, 0.25 / bedFoot);
                    half tone = PunchyStoneHash(bedCell + 9.1);
                    half gap = 1 - smoothstep(0.004, 0.012 + bedFoot, bedEdge);
                    half2 lean = mul(toMid, bedTurn) / 0.17 * 0.6 * (1 - gap);
                    float2 bigMid, bigCell;
                    float bigEdge = PunchyStoneRubble(mul(bedTurn, p) * 0.25, 8.3, bigMid, bigCell) / 0.25;
                    half big = bedStony * (PunchyStoneHash(bigCell + 2.2) < 0.15) * smoothstep(0.02, 0.06 + bedFoot, bigEdge - 0.15);
                    albedo *= lerp(1, lerp(0.55 + 0.9 * tone, 0.3, gap), cobbleOn * (1 - big));
                    albedo = lerp(albedo, dot(albedo, half3(0.3, 0.5, 0.2)).xxx * (0.5 + 0.5 * PunchyStoneHash(bigCell + 4.4)), big * 0.85);
                    half2 bigLean = mul(bigMid, bedTurn) / 0.17 * 0.8;
                    normalWS = normalize(normalWS - half3(lean.x, 0, lean.y) * cobbleOn * (1 - big) - half3(bigLean.x, 0, bigLean.y) * big);
                }
                // Paved ground (settlement streets and squares): cobbles up close, fading to plain stone grey before
                // the gaps could shimmer; the stones' domes catch the light.
                [branch] if (cobbleFade > 0.001)
                {
                    // W-34: stones paler and greyer than the ground, each its own shade and a little warmer or cooler,
                    // darker at the rim where they turn down into the gap, with broad patches of wear so the paving
                    // isn't one even tone from 30 m. The gaps hold dark earth with tufts of moss and grass.
                    half grey = dot(albedo, half3(0.3, 0.5, 0.2));
                    half patch = PunchyValueNoise(p * 0.21 + 4.7) - 0.5;
                    half3 stone = lerp(albedo, grey.xxx, 0.45) * (1.2 + cb.x * 0.55 + patch * 0.25)
                                * half3(1 + cbHue * 0.16, 1 + cbHue * 0.03, 1 - cbHue * 0.16) * lerp(0.6, 1, cbDome);
                    // W-108: worn stones in the ruts are rubbed flat and smooth: greyer, a touch darker, their rims
                    // less dark; sunk stones sit in shade with dirt washed over them.
                    stone = lerp(stone, grey.xxx * half3(0.86, 0.84, 0.8) * (0.9 + cb.x * 0.2) * lerp(0.9, 1, cbDome), wear);
                    stone *= lerp(1, half3(0.62, 0.58, 0.52), cbSunk);
                    half tuft = smoothstep(0.5 - sparse * 0.3, 0.72 - sparse * 0.2,
                                           PunchyValueNoise(p * 2.6 + 12.1) * 0.7 + PunchyValueNoise(p * 9.3) * 0.3)
                              * (1 - wear);   // nothing grows where the wheels run
                    half3 gap = lerp(albedo * half3(0.34, 0.29, 0.22), half3(0.10, 0.16, 0.05), tuft);
                    gap = lerp(gap, albedo * half3(0.62, 0.52, 0.4), wear);   // packed dust tamped into the joints
                    albedo = lerp(albedo, lerp(stone, gap, cb.y), cobbleFade);
                }
                [branch] if (crackOn * (crackLine + crackRim + 0.01) > 0.01)
                {
                    half mud = saturate(crackTone * 0.6 + (PunchyValueNoise(p * 0.045 + 6.2) - 0.35) * 0.9);
                    half3 plate = lerp(albedo, albedo * half3(0.84, 0.77, 0.68), mud * 0.7) * (1 + crackRim * 0.07);
                    plate = lerp(plate, half3(0.26, 0.21, 0.17), crackLine);
                    albedo = lerp(albedo, plate, crackOn);
                }
                // Rock strata (mesa cliffs, canyon walls): bands of darker red and paler cream rock by height, a thick
                // set and a thin one, wandering a little along the cliff. Broad enough to read from far off.
                [branch] if (input.strata > 0.01)
                {
                    float y = input.positionWS.y + (PunchyValueNoise(p * 0.02) - 0.5) * 6 + (PunchyValueNoise(p * 0.11) - 0.5) * 1.2;
                    half band = PunchyValueNoise(float2(y / 4.5, 7.1)) * 0.7 + PunchyValueNoise(float2(y / 1.1, 3.3)) * 0.3;
                    albedo *= lerp(1, lerp(half3(0.55, 0.45, 0.42), half3(1.45, 1.3, 1.08), smoothstep(0.3, 0.7, band)), input.strata);
                    // The rock grain's vertical streaks would drown the bands: mostly the bands, then.
                    rockShade = lerp(rockShade, 1, input.strata * 0.7);
                }
                // R-19: steep faces take the rock's colour: the biome's own steep surface (its slope layer already
                // picks red sandstone on the mesas, glass plate in the glass desert, grey rock in the mountains), its hue
                // kept, greyed only where grass grew (a grassy bank turns to stone, not green stone), then banded,
                // blocked and shaded under its ledges. Mesa strata already band the colour strongly, so the beds add less there.
                [branch] if (rockFace > 0.001)
                {
                    half luma = dot(albedo, half3(0.3, 0.5, 0.2));
                    half3 rock = lerp(albedo, luma.xxx * half3(1.03, 0.98, 0.92), 0.6 * input.extra.y);
                    half lessOnStrata = 1 - 0.6 * input.strata;
                    rock = PunchyRockShade(rock, rockBand, rockBlock, rockLedge, lessOnStrata);
                    albedo = lerp(albedo, rock, rockFace);
                }
                // R-34 row 2: steep faces (and the cliff kit pieces, drawn with this material) take their surface from the
                // shared stone (Materials/Stone.hlsl) on the beds and ledges above. Its footprint from the same reference pixels as
                // R-19's fades (screen size, not metres). Wet from rain (drying over time), shores and fall spray.
                half stoneOn = 0, stoneCrevice = 0, stoneWet = 0;
                half3 stoneN0 = normalWS;
                [branch] if (rockFace > 0.001 && _PunchyCaveDetailReady > 0)
                {
                    float ppmS = _PunchyTerrainDetailPpm > 0 ? _PunchyTerrainDetailPpm : 935 * detailFar / 110;
                    stoneOn = rockFace;
                    half realWet = max(max(wet, shore), seep);
                    stoneWet = PunchyStoneWetness(realWet);
                    half3 stoneAlbedo = albedo, stoneN = normalWS;
                    PunchyStoneSurface(input.positionWS, max(distance, 0.01) / ppmS, stoneWet, realWet, stoneAlbedo, stoneN, stoneCrevice);
                    albedo = lerp(albedo, stoneAlbedo, rockFace);
                    normalWS = normalize(lerp(normalWS, stoneN, rockFace));
                    // (Only the sky term follows the new normal: a second inline copy of the glow loops crashed FXC.)
                    inputData.bakedGI += SampleSH(normalWS) - SampleSH(inputData.normalWS);
                    inputData.normalWS = normalWS;
                }
                albedo *= rockShade;
                albedo *= 1 - burrowDarken;
                albedo = lerp(albedo, half3(0.33, 0.26, 0.20), saltDirt);
                // Under the grass blades (near the camera, where they're drawn) the ground takes their colour, so the
                // gaps between blades read as more grass rather than bare soil (GroundDetailSystem.GroundTint).
                half underGrass = input.extra.y * _PunchyGrassTint.x * (1 - smoothstep(_PunchyGrassTint.y * 0.7, _PunchyGrassTint.y, distance));
                albedo = lerp(albedo, albedo * half3(1.05, 1.16, 0.85), underGrass * 0.8);
                // Far grass (Zach, 11-08: a field shouldn't stop moving where the blades stop): past where the blades are
                // drawn, grassy ground carries the same gusts they show (the same noise, scrolled downwind at the same
                // rate, GroundDetail.hlsl), lighter where a gust bows the grass and darker between, in broad rolling bands.
                half farGrass = input.extra.y * smoothstep(_PunchyGrassTint.y * 0.6, _PunchyGrassTint.y, distance);
                [branch] if (farGrass > 0.01 && _PunchyCaveDetailReady > 0)
                {
                    float2 gustUV = p * 0.011 - _PunchyWindDirection * _PunchyClock * (0.025 + 0.06 * _PunchyWind);
                    half gust = smoothstep(0.3, 0.75, SAMPLE_TEXTURE2D_LOD(_PunchyCaveDetail, sampler_PunchyCaveDetail, gustUV, 0).b);
                    albedo *= 1 + (gust - 0.5) * 0.3 * farGrass * (0.4 + _PunchyWind);
                }
                albedo *= lerp(1, 0.72 - 0.12 * porosity, wet);   // (sand drinks it in: darker, not shinier)
                // The wet band is patchy (W-43b): dark mud in some stretches, grey shingle and stones in others, so the
                // bank reads as worn earth rather than a painted stripe.
                [branch] if (shore > 0.01)
                {
                    half bandMix = smoothstep(0.35, 0.7, PunchyValueNoise(p * 0.21 + 8.3) * 0.75 + PunchyValueNoise(p * 1.9) * 0.25);
                    // Shingle pebbles from the shared rubble (hash-jittered, turned cells): square grain cells read as a checker.
                    const float2x2 pebTurn = float2x2(0.8, -0.6, 0.6, 0.8);
                    float2 pebMid, pebCell;
                    float pebEdge = PunchyStoneRubble(mul(pebTurn, p) * 2, 5.9, pebMid, pebCell) / 2;
                    half pebGap = 1 - smoothstep(0.003, 0.01 + 1 / max(pxmR, 1e-3), pebEdge);
                    half3 shingle = lerp(albedo, dot(albedo, half3(0.3, 0.5, 0.2)).xxx * 1.35, 0.7) * (1 + (PunchyStoneHash(pebCell + 3.3) - 0.5) * 0.5 - pebGap * 0.25);
                    albedo = lerp(albedo, shingle, bandMix * shore * (1 - input.extra.y));
                }
                albedo *= lerp(1, 0.55, shore * (1 - 0.4 * input.extra.y));
                albedo = lerp(albedo * lerp(1, 0.45, seep), seepMossColor, seepMoss);
                surface.albedo = lerp(albedo, albedo * 0.6, puddle);
                half dryGloss = input.surface.a * (1 - crackOn * max(crackLine, 0.35 * crackTone));
                surface.smoothness = lerp(lerp(dryGloss, max(dryGloss, 0.45), sheen), 0.92, puddle);
                // (Wet stone brings its own shine below, in place of rain's sheen.)
                surface.smoothness = lerp(surface.smoothness, input.surface.a, stoneOn * stoneWet * (1 - puddle) * PunchyStoneSteepDamp(stoneN0));
                surface.metallic = input.extra.x;
                surface.occlusion = 1;
                // ---- W-174 row 3: mouth collar band weight (world lane; begin) ----
                // A mouth collar runs from its rim (BuildChunkMeshJob.SeamEpsilon, 0.001) down to its foot (CollarFoot, 0.002),
                // so on it the band reads 0 to 1 from the daylit ground down to where the cave walls take over; the ground
                // beside a rim sees it for a millimetre only. The collar dims towards its foot to meet the walls' shaded top.
                // Fades by the band's on-screen size (rule 20, DetailPolicy.ScreenSize): gone where 0.4 m spans < 2 px.
                {
                    float bandPpm = _PunchyTerrainDetailPpm > 0 ? _PunchyTerrainDetailPpm : 935 * detailFar / 110;
                    half collarBand = saturate((input.cave - 0.001) / 0.001) * saturate((0.4 * bandPpm / max(distance, 0.01) - 2) / 4);
                    surface.albedo *= lerp(1, 0.8, collarBand);
                    surface.occlusion = lerp(1, 0.55, collarBand);
                }
                // ---- W-174 row 3: mouth collar band weight (end) ----
                surface.emission = input.emission * _EmissionScale;
                surface.alpha = 1;

                half4 color = UniversalFragmentPBR(inputData, surface);
                color.rgb += PunchyGlintLight(lit.sun, glitter);
                [branch] if (stoneOn * stoneWet > 0.01)
                {
                    Light stoneSun = GetMainLight(inputData.shadowCoord);
                    half3 stoneV = inputData.viewDirectionWS;
                    color.rgb += (stoneSun.color * stoneSun.shadowAttenuation * PunchyStoneSpec(normalWS, stoneN0, stoneV, stoneSun.direction, stoneCrevice, stoneWet)
                                + SampleSH(reflect(-stoneV, normalWS)) * PunchyStoneFresnel(normalWS, stoneV, stoneCrevice, stoneWet)) * stoneOn * (1 - puddle);
                }

                // Puddles read like the rivers (W-43b): looking down, a dark see-through film over the ground (a cool
                // tint, like the water body); at grazing angles the live sky, by the water's Fresnel, off a surface
                // that rain rings stir while it rains, plus the sun's glint. Was a flat 35-90% sky wash, which under
                // a rain sky read as plain grey.
                [branch] if (puddle > 0.01)
                {
                    float3 v = inputData.viewDirectionWS;
                    half rain = PunchyWetnessAt(p).g * (1 - smoothstep(20, 60, refDistance));
                    float2 ripple = rain > 0.01 ? PuddleRings(p, _PunchyClock) * rain * 0.35 : float2(0, 0);
                    float3 n = normalize(float3(-ripple.x, 1, -ripple.y));
                    float3 r = reflect(-v, n);
                    r.y = max(r.y, 0.03);
                    // (A shallow sheet mirrors more than deep water seen from above, so the floor is well over
                    // water's 2%: puddles must read as sky even when looked down on.)
                    half fresnel = 0.35 + 0.65 * pow(1 - saturate(dot(n, v)), 5);
                    half3 body = color.rgb * half3(0.42, 0.47, 0.5);
                    Light sun = lit.sun;
                    half glint = pow(saturate(dot(r, sun.direction)), 600) * sun.shadowAttenuation * 3;
                    half3 film = lerp(body, PunchySkyColor(r, false, true), fresnel) + sun.color * glint;
                    color.rgb = lerp(color.rgb, film, puddle);
                }

                color.rgb += PunchyGlintLight(lit.sun, frostGlint);
                // Cloud shadows and, past the real shadows, the wide cached ones of the huge things (R-5): dim the share
                // of the light that comes straight from the sun. The wide shadow takes the darker of itself and the real
                // shadow where they overlap, so it never doubles (Surface.hlsl).
                color.rgb = PunchySurfaceSunDim(color.rgb, ps, lit, inputData.bakedGI);

                color.rgb = PunchySurfaceFinish(color.rgb, ps);
                return color;
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ZWrite On
            ZTest LEqual
            ColorMask 0

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile_instancing
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DOTS.hlsl"
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW

            #include "TerrainSurface.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            float3 _LightDirection;
            float3 _LightPosition;

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float cave : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            Varyings Vert(TerrainAttributes input)
            {
                Varyings o = (Varyings)0;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, o);
                o.cave = input.morph.w;

                // Collapse skirts onto their top edge so they cast no shadow.
                float3 positionWS = TransformObjectToWorld(TerrainPositionOS(input) + float3(0, max(input.extra.w, 0), 0));
                float3 normalWS = TransformObjectToWorldNormal(input.normalOS);
            #if _CASTING_PUNCTUAL_LIGHT_SHADOW
                float3 lightDirectionWS = normalize(_LightPosition - positionWS);
            #else
                float3 lightDirectionWS = _LightDirection;
            #endif
                o.positionCS = ApplyShadowClamping(TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, lightDirectionWS)));
                return o;
            }

            half4 Frag(Varyings input) : SV_Target
            {
                TerrainCaveClip(input.cave);
                return 0;
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode" = "DepthOnly" }
            ZWrite On
            ColorMask R

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile_instancing
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DOTS.hlsl"

            #include "TerrainSurface.hlsl"

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float cave : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            Varyings Vert(TerrainAttributes input)
            {
                Varyings o = (Varyings)0;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, o);
                o.positionCS = TransformObjectToHClip(TerrainPositionOS(input));
                o.cave = input.morph.w;
                return o;
            }

            half Frag(Varyings input) : SV_Target
            {
                TerrainCaveClip(input.cave);
                return input.positionCS.z;
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthNormals"
            Tags { "LightMode" = "DepthNormals" }
            ZWrite On

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile_instancing
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DOTS.hlsl"
            #include_with_pragmas "Packages/com.unity.render-pipelines.universal/ShaderLibrary/RenderingLayers.hlsl"

            #include "TerrainSurface.hlsl"

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                half3  normalWS   : TEXCOORD0;
                float  cave       : TEXCOORD1;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            Varyings Vert(TerrainAttributes input)
            {
                Varyings o = (Varyings)0;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, o);
                o.positionCS = TransformObjectToHClip(TerrainPositionOS(input));
                o.normalWS = TransformObjectToWorldNormal(input.normalOS);
                o.cave = input.morph.w;
                return o;
            }

            void Frag(Varyings input, out half4 outNormalWS : SV_Target0
            #ifdef _WRITE_RENDERING_LAYERS
                , out uint outRenderingLayers : SV_Target1
            #endif
            )
            {
                TerrainCaveClip(input.cave);
                outNormalWS = half4(NormalizeNormalPerPixel(input.normalWS), 0);
            #ifdef _WRITE_RENDERING_LAYERS
                outRenderingLayers = EncodeMeshRenderingLayer();
            #endif
            }
            ENDHLSL
        }
    }
}
