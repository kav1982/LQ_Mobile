// Recreation of the shipped MMN/FX/FX_Opaque_VertexOffset_Shadow.
//
// Properties, tags and render states follow the extracted contract
// (Contracts/Original/MMN_FX_FX_Opaque_VertexOffset_Shadow.contract.json).
// Maths are read from the shader in AssetPackages/0364.blob chunk 416; its D3D11 bytecode is
// dumped into _re_work/shader_contracts/MMN_FX_FX_Opaque_VertexOffset_Shadow.asm.txt.
//
// Opaque cutout whose vertices sway on a sine. Vertex colour B is the per-vertex weight: it
// shifts the phase by (B * 2 - 1) * _SinScope * 0.1 and scales the amplitude from 1 down to
// _Sphereofinfluence. The speed is max(TEXCOORD1.w, _TimeSpeed).
// _OffsetMode ParticleSystem moves along normalize(cross(TEXCOORD1.xyz, _VelocityVector)),
// TEXCOORD1 being a particle custom vertex stream; Generic moves along _VelocityVector as is.
// Fragment: MainTex * _Color * _Intensity_Color, clipped on that alpha, plus
// min(pow(1 - N.V, _FresnelRange), 1) * _FresnelColor * _FresnelPower.
// The ShadowCaster pass applies the same sway and clips on MainTex alpha at the raw mesh UV
// (no _MainTex_ST), as shipped.
//
// NOT-IMPLEMENTED: FOG_LINEAR (_FogReceive has no effect). DEBUG_DISPLAY.
Shader "MMN/FX/FX_Opaque_VertexOffset_Shadow"
{
    Properties
    {
        [Enum(UnityEngine.Rendering.CullMode)] [Header(Z Buffer)] [Space(10)] _CullMode ("Cull Mode", Float) = 0
        [ToggleUI] [Space(10)] _LightReceive ("LightReceive", Range(0, 1)) = 0
        _LightRatio ("lightRatio", Range(0, 1)) = 1
        [ToggleUI] _FogReceive ("FogReceive", Range(0, 1)) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 0
        [Enum(ParticleSystem, 0, Generic, 1)] _OffsetMode ("오프셋 모드 설정", Float) = 0
        [Header(Base Color Settings)] [Space()] _MainTex (" 메인 텍스처 (RGB : 색상 / A : 알파 컷오프)", 2D) = "white" {}
        _Color ("기본 컬러", Color) = (1,1,1,1)
        _Intensity_Color ("기본 컬러 강도", Float) = 1
        _AlphaCutoff ("알파 컷오프 (메인 텍스처 A 채널 사용)", Range(0, 1)) = 0.5
        [Header(Fresnel)] [Space(10)] _FresnelColor ("프레넬 컬러", Color) = (0,0,0,1)
        [PowerSlider(2)] _FresnelRange ("프레넬 범위", Range(0, 10)) = 2
        [PowerSlider(2)] _FresnelPower ("프레넬 파워", Range(0, 20)) = 10
        [Space(10)] [Header(Vertex Movment Settings)] [Space()] _Sphereofinfluence ("움직임 영향력 범위", Range(0, 0.9)) = 0.9
        _VelocityVector ("움직일 방향 축 설정", Vector) = (0,1,0,0)
        _TimeSpeed ("움직임 속도", Float) = 1
        _Threshold ("움직임 강도", Float) = 10
        _SinScope ("움직임 노이즈 조절", Float) = 20
    }

    SubShader
    {
        Tags
        {
            "Queue" = "Geometry"
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
            "ShaderModel" = "4.5"
        }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        #include "../Include/MMN_FX_Common.hlsl"

        TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);

        CBUFFER_START(UnityPerMaterial)
            float4 _MainTex_ST;
            half4 _Color;
            half4 _FresnelColor;
            float4 _VelocityVector;
            half _CullMode;
            half _LightReceive;
            half _LightRatio;
            half _FogReceive;
            half _ZTest;
            half _OffsetMode;
            half _Intensity_Color;
            half _AlphaCutoff;
            half _FresnelRange;
            half _FresnelPower;
            float _Sphereofinfluence;
            float _TimeSpeed;
            float _Threshold;
            float _SinScope;
        CBUFFER_END

        float3 SwayPositionOS(float3 positionOS, float4 uv1, float weight)
        {
            float phase = MMN_FxTime() * max(uv1.w, _TimeSpeed)
                        + (weight * 2.0 - 1.0) * _SinScope * 0.1;
            float wave = sin(phase) * (weight * (_Sphereofinfluence - 1.0) + 1.0);
            float3 dir = _OffsetMode <= 0.5
                ? normalize(cross(uv1.xyz, _VelocityVector.xyz))
                : _VelocityVector.xyz;
            return wave * dir * _Threshold + positionOS;
        }
        ENDHLSL

        Pass
        {
            // No LightMode tag in the shipped pass, so URP draws it as SRPDefaultUnlit.
            Name "Base"
            Blend One Zero
            BlendOp Add
            ZWrite On
            ZTest [_ZTest]
            Cull [_CullMode]

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv0 : TEXCOORD0;
                float4 uv1 : TEXCOORD1;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 viewDirWS : TEXCOORD1;
                float3 normalWS : TEXCOORD2;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                float3 positionOS = SwayPositionOS(v.positionOS.xyz, v.uv1, v.color.b);
                float3 positionWS = TransformObjectToWorld(positionOS);
                o.positionCS = TransformWorldToHClip(positionWS);
                o.uv = v.uv0 * _MainTex_ST.xy + _MainTex_ST.zw;
                o.viewDirWS = GetWorldSpaceViewDir(positionWS);
                o.normalWS = TransformObjectToWorldNormal(v.normalOS);
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                half4 base = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv) * _Color;
                clip(base.a * _Intensity_Color - _AlphaCutoff);
                base *= _Intensity_Color;

                float3 viewDir = SafeNormalize(i.viewDirWS);
                float3 normal = normalize(i.normalWS);
                half fresnel = min(pow(abs(1.0 - dot(normal, viewDir)), _FresnelRange), 1.0);
                half3 color = fresnel * _FresnelColor.rgb * _FresnelPower + base.rgb;

                color = MMN_LightReceive(color, _LightReceive, _LightRatio);
                return half4(color, base.a);
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ColorMask 0
            ZWrite On
            ZTest LEqual
            Cull [_CullMode]

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW

            #include "Packages/com.unity.render-pipelines.core/ShaderLibrary/CommonMaterial.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            float3 _LightDirection;
            float3 _LightPosition;

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float4 uv0 : TEXCOORD0;
                float4 uv1 : TEXCOORD1;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float4 uv0 : TEXCOORD0;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                float3 positionOS = SwayPositionOS(v.positionOS.xyz, v.uv1, v.color.b);
                float3 positionWS = TransformObjectToWorld(positionOS);
                float3 normalWS = TransformObjectToWorldNormal(v.normalOS);

                #if _CASTING_PUNCTUAL_LIGHT_SHADOW
                    float3 lightDirectionWS = normalize(_LightPosition - positionWS);
                #else
                    float3 lightDirectionWS = _LightDirection;
                #endif

                o.positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, lightDirectionWS));
                #if UNITY_REVERSED_Z
                    o.positionCS.z = min(o.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #else
                    o.positionCS.z = max(o.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #endif
                o.uv0 = v.uv0;
                return o;
            }

            half4 frag(Varyings i) : SV_TARGET
            {
                clip(SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv0.xy).a - _AlphaCutoff);
                return 0;
            }
            ENDHLSL
        }
    }
    FallBack Off
}
