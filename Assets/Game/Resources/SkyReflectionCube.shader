Shader "Punchy/SkyReflectionCube"
{
    // The sky as water reflects it (PunchySkyColor without discs, clouds approximated), drawn one cube face at a time
    // by SkyReflectionCube.cs into a small cube map the water samples instead of working the sky out per pixel.
    // Loaded with Resources.Load.
    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" }

        Pass
        {
            // Only drawn by SkyReflectionCube's command buffer (its light mode matches no URP pass).
            Name "SkyReflectionCube"
            Tags { "LightMode" = "SkyReflectionCube" }
            ZWrite Off
            ZTest Always
            Cull Off

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex Vert
            #pragma fragment Frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "../Shaders/Sky.hlsl"

            float4 _PunchySkyCubeFace;   // x the face (0-5: +X -X +Y -Y +Z -Z), y one over its size in texels

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
            };

            // One triangle over the whole face.
            Varyings Vert(uint id : SV_VertexID)
            {
                Varyings o;
                float2 uv = float2((id << 1) & 2, id & 2);
                o.positionCS = float4(uv * 2 - 1, 0, 1);
                return o;
            }

            // The direction a face's texel looks along (the D3D cube layout, texel rows from the top).
            float3 FaceDirection(int face, float2 st)
            {
                float s = st.x, t = st.y;
                [flatten] switch (face)
                {
                    case 0: return float3(1, -t, -s);
                    case 1: return float3(-1, -t, s);
                    case 2: return float3(s, 1, t);
                    case 3: return float3(s, -1, -t);
                    case 4: return float3(s, -t, 1);
                    default: return float3(-s, -t, -1);
                }
            }

            half4 Frag(Varyings input) : SV_Target
            {
                float2 st = input.positionCS.xy * _PunchySkyCubeFace.y * 2 - 1;
                float3 dir = normalize(FaceDirection((int)_PunchySkyCubeFace.x, st));
                // Water clamps its reflected ray at least this far up, so below it only the bottom face's edge is read.
                dir.y = max(dir.y, 0.03);
                return half4(PunchySkyColor(dir, false, true), 1);
            }
            ENDHLSL
        }
    }
}
