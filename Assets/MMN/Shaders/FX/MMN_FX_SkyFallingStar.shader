// Recreation of the shipped MMN/FX/SkyFallingStar.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_SkyFallingStar.contract.json).
// Programs are transcribed from the D3D11 bytecode dumped from
// AssetPackages/0323.blob chunk 543 into
// _re_work/shader_contracts/MMN_FX_SkyFallingStar.asm.txt.
//
// MainTex * vertex colour; _Intensity_Color scales RGB only.
//
// The shipped pass is tagged LightMode "SkyLit", a client-only sky pass. It is left untagged
// here so URP draws it as SRPDefaultUnlit.
Shader "MMN/FX/SkyFallingStar"
{
    Properties
    {
        _MainTex ("Particle Texture", 2D) = "white" {}
        _Intensity_Color ("Intensity_Color", Float) = 1
    }

    SubShader
    {
        Tags
        {
            "Queue" = "Transparent-400"
            "RenderType" = "Transparent"
            "RenderPipeline" = "UniversalPipeline"
        }
        LOD 300

        Pass
        {
            Name "ForwardLit"
            Blend SrcAlpha One
            BlendOp Add
            ZWrite Off
            ZTest LEqual
            ZClip Off
            Cull Off

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                float _Intensity_Color;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv : TEXCOORD0;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o;
                o.positionCS = TransformObjectToHClip(v.positionOS.xyz);
                o.uv = v.uv * _MainTex_ST.xy + _MainTex_ST.zw;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                half4 color = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv) * i.color;
                return half4(color.rgb * _Intensity_Color, color.a);
            }
            ENDHLSL
        }
    }
    FallBack Off
}
