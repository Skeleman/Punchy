using UnityEngine;
using UnityEngine.Rendering;

namespace Punchy.Rendering
{
    /// <summary>
    /// The sky as the water reflects it, kept in a small cube map. Water.shader used to work out the whole live sky
    /// (gradient, sun glow, cirrus, the one-sample clouds, the moon's halo) in every water pixel, ~5.5 ms of GPU a frame
    /// at a river on High (q211). Now one cube face (Size x Size) is drawn a frame from the main camera's position with
    /// the same function (Resources/SkyReflectionCube.shader), so the whole cube is at most FaceCount frames old, and the
    /// water reads it once. Weather, time of day and the camera's height still show, a few frames late.
    /// Cosmetic and local: each client draws its own. "-oldskyreflect" keeps the per-pixel sky, for A/B.
    /// </summary>
    public class SkyReflectionCube : MonoBehaviour
    {
        /// <summary>Off with "-oldskyreflect": the water works the sky out per pixel, as before.</summary>
        public static bool Enabled = System.Array.IndexOf(System.Environment.GetCommandLineArgs(), "-oldskyreflect") < 0;
        /// <summary>Texels along a face's edge: ~0.7 degrees a texel, under what the water's ripples blur.</summary>
        public const int Size = 128;
        const int FaceCount = 6;

        static readonly int CubeId = Shader.PropertyToID("_PunchySkyCube");
        static readonly int ReadyId = Shader.PropertyToID("_PunchySkyCubeReady");
        static readonly int FaceId = Shader.PropertyToID("_PunchySkyCubeFace");
        static readonly int CameraPosId = Shader.PropertyToID("_WorldSpaceCameraPos");

        static SkyReflectionCube instance;
        RenderTexture cube;
        Material material;
        CommandBuffer commands;
        int face, drawn;

        [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.AfterSceneLoad)]
        static void Create()
        {
            if (instance != null)
                return;
            var go = new GameObject("SkyReflectionCube");
            DontDestroyOnLoad(go);
            instance = go.AddComponent<SkyReflectionCube>();
        }

        void LateUpdate()
        {
            var cam = Camera.main;
            if (!Enabled || cam == null || !Setup())
            {
                Shader.SetGlobalFloat(ReadyId, 0f);
                return;
            }
            // The sky's clouds and cirrus are placed from the camera, so the face is drawn from the main camera's
            // position (URP sets the global again for each camera it renders).
            commands.Clear();
            commands.SetGlobalVector(CameraPosId, cam.transform.position);
            commands.SetGlobalVector(FaceId, new Vector4(face, 1f / Size, 0, 0));
            commands.SetRenderTarget(new RenderTargetIdentifier(cube, 0, (CubemapFace)face));
            commands.DrawProcedural(Matrix4x4.identity, material, 0, MeshTopology.Triangles, 3);
            Graphics.ExecuteCommandBuffer(commands);
            face = (face + 1) % FaceCount;
            if (drawn < FaceCount)
                drawn++;
            Shader.SetGlobalTexture(CubeId, cube);
            // Only read once every face has been drawn.
            Shader.SetGlobalFloat(ReadyId, drawn >= FaceCount ? 1f : 0f);
        }

        bool Setup()
        {
            if (material == null)
            {
                var shader = Resources.Load<Shader>("SkyReflectionCube");
                if (shader == null)
                    return false;
                material = new Material(shader) { name = "Sky reflection cube" };
            }
            if (cube == null)
            {
                cube = new RenderTexture(Size, Size, 0, RenderTextureFormat.ARGBHalf)
                {
                    name = "Sky reflection cube", dimension = TextureDimension.Cube, useMipMap = false,
                    filterMode = FilterMode.Bilinear, wrapMode = TextureWrapMode.Clamp
                };
                cube.Create();
                drawn = 0;
            }
            commands ??= new CommandBuffer { name = "Sky reflection cube" };
            return true;
        }

        void OnDestroy()
        {
            Shader.SetGlobalFloat(ReadyId, 0f);
            if (cube != null)
                cube.Release();
            commands?.Release();
            if (instance == this)
                instance = null;
        }
    }
}
