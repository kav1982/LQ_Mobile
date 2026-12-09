using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace WeaponOutlineRepro
{
    public class WeaponTwoPassOutlineFeature : ScriptableRendererFeature
    {
        static readonly int GlobalWeaponTextureId = Shader.PropertyToID("_Global_Weapon_Texture");

        public Texture2D globalWeaponTexture;

        class OutlinePass : ScriptableRenderPass
        {
            readonly ShaderTagId _tag = new ShaderTagId("TwoPassOutline");
            FilteringSettings _filter = new FilteringSettings(RenderQueueRange.opaque);

            public OutlinePass()
            {
                renderPassEvent = RenderPassEvent.BeforeRenderingTransparents;
            }

            public override void Execute(ScriptableRenderContext context, ref RenderingData renderingData)
            {
                DrawingSettings drawing = CreateDrawingSettings(_tag, ref renderingData, renderingData.cameraData.defaultOpaqueSortFlags);
                context.DrawRenderers(renderingData.cullResults, ref drawing, ref _filter);
            }
        }

        OutlinePass _pass;

        public override void Create()
        {
            _pass = new OutlinePass();
        }

        public override void AddRenderPasses(ScriptableRenderer renderer, ref RenderingData renderingData)
        {
            CameraType type = renderingData.cameraData.cameraType;
            if (type == CameraType.Preview || type == CameraType.Reflection)
                return;
            if (globalWeaponTexture != null)
                Shader.SetGlobalTexture(GlobalWeaponTextureId, globalWeaponTexture);
            renderer.EnqueuePass(_pass);
        }
    }
}
