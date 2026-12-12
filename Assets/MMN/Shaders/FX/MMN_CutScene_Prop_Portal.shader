// Recreation of the shipped MMN/CutScene/Prop_Portal.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_CutScene_Prop_Portal.contract.json).
// Programs are transcribed from the D3D11 bytecode dumped from
// AssetPackages/0733.blob chunk 146 into
// _re_work/shader_contracts/MMN_CutScene_Prop_Portal.asm.txt.
//
// A stencil cap: the fragment program returns (0,0,0,0), so under SrcAlpha / OneMinusSrcAlpha
// the colour target is left as it was and the pass only writes stencil (and depth when
// _ZWrite is on).
//
// The shipped pass is tagged LightMode "BG", a client-only pass. It is left untagged here so
// URP draws it as SRPDefaultUnlit.
Shader "MMN/CutScene/Prop_Portal"
{
    Properties
    {
        [Header(Stencil Options)] [Space] _StencilRef ("Stencil Ref", Float) = 1
        [MaterialEnum(UnityEngine.Rendering.CompareFunction)] _StencilComp ("Stencil Comp", Float) = 8
        [MaterialEnum(UnityEngine.Rendering.StencilOp)] _StencilPass ("Stencil Pass", Float) = 2
        [Header(Rendering Options)] [Space] [MaterialEnum(Off, 0, On, 1)] _ZWrite ("ZWrite", Float) = 0
        [MaterialEnum(Off, 0, Front, 1, Back, 2)] _Cull ("Cull", Float) = 2
    }

    SubShader
    {
        Tags
        {
            "Queue" = "Geometry+1"
            "RenderType" = "Transparent"
            "RenderPipeline" = "UniversalPipeline"
        }
        LOD 100

        Pass
        {
            Name "Base"
            Blend SrcAlpha OneMinusSrcAlpha
            BlendOp Add
            ZWrite [_ZWrite]
            ZTest LEqual
            Cull [_Cull]

            Stencil
            {
                Ref [_StencilRef]
                Comp [_StencilComp]
                Pass [_StencilPass]
                Fail Keep
                ZFail Keep
            }

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float _StencilRef;
                float _StencilComp;
                float _StencilPass;
                float _ZWrite;
                float _Cull;
            CBUFFER_END

            float4 vert(float4 positionOS : POSITION) : SV_POSITION
            {
                return TransformObjectToHClip(positionOS.xyz);
            }

            half4 frag() : SV_Target
            {
                return half4(0.0h, 0.0h, 0.0h, 0.0h);
            }
            ENDHLSL
        }
    }
    FallBack Off
}
