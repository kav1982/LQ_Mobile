// Recreation of the shipped MMN/FX/Amplify shader/FX_FlipBook_01.
//
// Properties, tags and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_FlipBook_01.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/Starter/0011.blob chunk 78 into
// _re_work/shader_contracts/MMN_FX_Amplify_shader_FX_FlipBook_01.asm.txt.
//
// Amplify Flipbook node off raw _TimeParameters.x * _Speed, rows counted from the top.
// _NoiseTex.g - 0.5 distorts the flipbook UV by _Distortion_X/Y_Power1. Alpha is
// main alpha (G when _Use_G_Channel_Alpha) * _AddNoiseTex.g, remapped by _Default.
// The colour gradation only tints RGB; the gradient's alpha is unused.
// ShadowCaster clips at alpha 0.15.
//
// NOT-IMPLEMENTED: FOG_LINEAR (client height/dim fog off _Global_Fog* globals only the game sets).
// DEBUG_DISPLAY.
Shader "MMN/FX/Amplify shader/FX_FlipBook_01"
{
    Properties
    {
        _EmissionColor ("Emission Color", Color) = (1,1,1,1)
        _AlphaCutoff ("Alpha Cutoff ", Range(0, 1)) = 0.5
        _Mode ("Mode", Float) = -1
        _TransitionValue ("TransitionValue", Range(0, 1)) = 1
        _SpawnTransition ("SpawnTransition", Range(0, 1)) = 0
        _RaycastHarftoneClip ("raycastHarftoneClip", Range(0, 1)) = 0
        _RaycastMinimumAlpha ("minimumAlpha", Range(0, 1)) = 0
        [ToggleUI] _NearPlaneAlpha ("nearPlaneAlpha", Range(0, 18)) = 0
        _NearPlaneAlphaEdge ("nearPlaneAlphaEdge", Vector) = (0.1,1,2,4)
        [ToggleUI] _NearPlaneInvertDistance ("nearPlaneInvertDistance", Range(0, 1)) = 0
        [ToggleUI] _NearPlaneDirectionMode ("nearPlaneDirectionMode", Range(0, 1)) = 0
        [ToggleUI] _NearPlaneDitherMode ("nearPlaneDither", Range(0, 1)) = 0
        [ToggleUI] _LightReceive ("LightReceive", Range(0, 1)) = 0
        _LightRatio ("lightRatio", Range(0, 1)) = 1
        [ToggleUI] _SoftParticle ("SoftParticle", Range(0, 1)) = 0
        _SoftParticleNearFadeDistance ("Soft Particle Near Fade", Float) = 0
        _SoftParticleFarFadeDistance ("Soft Particle Far Fade", Float) = 1
        [ToggleUI] _FogReceive ("FogReceive", Range(0, 1)) = 0
        _SoftParticleFadeOutRange ("SoftParticleFadeOutRange", Range(0, 10)) = 1
        [Toggle(_RAYCAST_ON)] _Raycast ("_Raycast", Float) = 1
        _NearPlaneDirectionValue ("nearPlaneDirectionValue", Vector) = (0,0.5,0,0)
        [Header(Main Texture)] _MainTex ("MainTex", 2D) = "white" {}
        [Toggle] _Use_G_Channel_Alpha ("Use_G_Channel_Alpha", Float) = 0
        [Header(Flipbook)] [Space()] _Colums ("Colums", Float) = 1
        _Rows ("Rows", Float) = 1
        _Speed ("Speed", Float) = 1
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        _Noise_Y_Speed1 ("Noise_Y_Speed", Float) = 1
        [Header(Distortion)] [Space()] _Distortion_X_Power1 ("Distortion_X_Power", Float) = 0
        _Distortion_Y_Power1 ("Distortion_Y_Power", Float) = 0
        [Header(AddNoise Texture)] [Space()] _AddNoiseTex ("AddNoiseTex", 2D) = "white" {}
        _AddNoise_X_Speed ("AddNoise_X_Speed", Float) = 1
        _AddNoise_Y_Speed ("AddNoise_Y_Speed", Float) = 1
        _Default ("Default", Float) = 0
        [Enum(Alpha,0,UV,1)] [Header(Color)] [Space()] _ColorGradation ("Color Gradation", Float) = 0
        _MainColor ("Main Color", Color) = (1,1,1,1)
        _SubColor ("Sub Color", Color) = (1,1,1,1)
        [Space(5)] _Color_Offset ("Color_Offset", Float) = 0
        _Color_Range ("Color_Range", Float) = 1
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        _Intensity_Alpha ("Intensity_Alpha", Float) = 1
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        [Enum(UnityEngine.Rendering.BlendMode)] [Header(Rendering Options)] [Space()] _BlendSrc ("Blend Src", Float) = 5
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendSrcA ("Blend Src Alpha", Float) = 1
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        _EffectAlpha ("EffectAlpha", Float) = 1
    }

    SubShader
    {
        Tags
        {
            "Queue" = "Transparent"
            "RenderType" = "Transparent"
            "RenderPipeline" = "UniversalPipeline"
        }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        CBUFFER_START(UnityPerMaterial)
            float4 _MainTex_ST;
            float4 _NoiseTex_ST;
            float4 _AddNoiseTex_ST;
            half4 _EmissionColor;
            float4 _NearPlaneAlphaEdge;
            float4 _NearPlaneDirectionValue;
            half4 _MainColor;
            half4 _SubColor;
            half _AlphaCutoff;
            half _Mode;
            half _TransitionValue;
            half _SpawnTransition;
            half _RaycastHarftoneClip;
            half _RaycastMinimumAlpha;
            half _NearPlaneAlpha;
            half _NearPlaneInvertDistance;
            half _NearPlaneDirectionMode;
            half _NearPlaneDitherMode;
            half _LightReceive;
            half _LightRatio;
            half _SoftParticle;
            float _SoftParticleNearFadeDistance;
            float _SoftParticleFarFadeDistance;
            half _FogReceive;
            half _SoftParticleFadeOutRange;
            half _Raycast;
            half _Use_G_Channel_Alpha;
            float _Colums;
            float _Rows;
            float _Speed;
            float _Noise_Y_Speed1;
            float _Distortion_X_Power1;
            float _Distortion_Y_Power1;
            float _AddNoise_X_Speed;
            float _AddNoise_Y_Speed;
            half _Default;
            half _ColorGradation;
            half _Color_Offset;
            half _Color_Range;
            half _Intensity_Color;
            half _Intensity_Alpha;
            half _ZTest;
            half _BlendSrc;
            half _BlendDst;
            half _BlendSrcA;
            half _CullMode;
            half _EffectAlpha;
        CBUFFER_END

        TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
        TEXTURE2D(_NoiseTex); SAMPLER(sampler_NoiseTex);
        TEXTURE2D(_AddNoiseTex); SAMPLER(sampler_AddNoiseTex);

        float FlipBook_FxTime()
        {
            return frac(_TimeParameters.x * 0.001) * 1000.0;
        }

        float2 FlipBook_UV(float2 uv)
        {
            float total = min(_Colums * _Rows + 1.0, _Colums * _Rows);
            float index = floor(fmod(_TimeParameters.x * _Speed / total, 1.0) * total);
            index += index < 0.0 ? total : 0.0;
            float column = round(fmod(index / _Colums, 1.0) * _Colums);
            float row = round(fmod((index - column) / _Colums / _Rows, 1.0) * _Rows);
            float2 tile = 1.0 / float2(_Colums, _Rows);
            float2 offset = tile * float2(column, trunc(_Rows - 1.0) - row);

            float2 flipUV = (uv * _MainTex_ST.xy + _MainTex_ST.zw) * tile + offset;
            float2 noiseUV = uv * _NoiseTex_ST.xy + _NoiseTex_ST.zw;
            noiseUV.y += FlipBook_FxTime() * _Noise_Y_Speed1;
            half noise = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, noiseUV).g - 0.5h;
            return flipUV + noise * float2(_Distortion_X_Power1, _Distortion_Y_Power1);
        }

        half FlipBook_Alpha(half4 mainTex, float2 uv)
        {
            half alpha = lerp(mainTex.a, mainTex.g, _Use_G_Channel_Alpha);
            float2 addUV = uv * _AddNoiseTex_ST.xy + _AddNoiseTex_ST.zw
                         + FlipBook_FxTime() * float2(_AddNoise_X_Speed, _AddNoise_Y_Speed);
            alpha *= SAMPLE_TEXTURE2D(_AddNoiseTex, sampler_AddNoiseTex, addUV).g;
            return (alpha - _Default) / (1.0h - _Default) * _Intensity_Alpha;
        }
        ENDHLSL

        Pass
        {
            Name "Unlit"
            Blend [_BlendSrc] [_BlendDst], [_BlendSrcA] [_BlendDst]
            BlendOp Add
            ZWrite Off
            ZTest [_ZTest]
            Cull [_CullMode]

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma shader_feature_local_fragment _RAYCAST_ON

            #define MMN_FX_USE_DEPTH

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "../Include/MMN_FX_Common.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float4 uv0 : TEXCOORD0;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float4 screenPos : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                VertexPositionInputs positions = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = positions.positionCS;
                o.positionWS = positions.positionWS;
                o.screenPos = positions.positionNDC;
                o.uv = v.uv0.xy;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                half4 mainTex = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, FlipBook_UV(i.uv));
                half3 texRgb = mainTex.rgb * i.color.rgb
                             + _Use_G_Channel_Alpha * (i.color.rgb - i.color.rgb * mainTex.rgb);

                half rawAlpha = FlipBook_Alpha(mainTex, i.uv) * i.color.a;
                half gradeSrc = lerp(rawAlpha, (half)i.uv.x, _ColorGradation);
                half grade = saturate((gradeSrc + _Color_Offset) * _Color_Range);
                half3 tint = lerp(_SubColor.rgb, _MainColor.rgb, grade);
                half3 color = texRgb * _Intensity_Color * tint;

                half alpha = saturate(rawAlpha) * saturate(_EffectAlpha);
                alpha *= MMN_NearPlaneFade(i.positionWS, i.screenPos, _NearPlaneAlpha,
                                           _NearPlaneAlphaEdge, _NearPlaneInvertDistance,
                                           _NearPlaneDirectionMode, _NearPlaneDirectionValue,
                                           _RaycastMinimumAlpha, _NearPlaneDitherMode);
                #if defined(_RAYCAST_ON)
                alpha *= saturate(max(1.0h - _RaycastHarftoneClip, _RaycastMinimumAlpha));
                #endif
                color = MMN_LightReceive(color, _LightReceive, _LightRatio);
                alpha *= MMN_SoftParticleFade(i.screenPos, _SoftParticle,
                                              _SoftParticleNearFadeDistance,
                                              _SoftParticleFarFadeDistance,
                                              _SoftParticleFadeOutRange);

                MMN_ApplyModeTransition(color, alpha, _Mode, _TransitionValue, _SpawnTransition);
                return half4(color, alpha);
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
            Cull Off

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            float3 _LightDirection;
            float3 _LightPosition;

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float4 uv0 : TEXCOORD0;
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
                Varyings o = (Varyings)0;
                float3 positionWS = TransformObjectToWorld(v.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(v.normalOS);
                #if defined(_CASTING_PUNCTUAL_LIGHT_SHADOW)
                float3 lightDir = normalize(_LightPosition - positionWS);
                #else
                float3 lightDir = _LightDirection;
                #endif
                o.positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, lightDir));
                #if UNITY_REVERSED_Z
                o.positionCS.z = min(o.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #else
                o.positionCS.z = max(o.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #endif
                o.uv = v.uv0.xy;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                half4 mainTex = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, FlipBook_UV(i.uv));
                clip(saturate(FlipBook_Alpha(mainTex, i.uv) * i.color.a) - 0.15h);
                return 0;
            }
            ENDHLSL
        }
    }
    FallBack Off
}
