// Recreation of the shipped MMN/FX/Amplify shader/FX_Beam.
//
// Properties, tags and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Beam.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/0157.blob chunk 53 into
// _re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Beam.asm.txt.
//
// _NoiseTex.g - _Distortion_Offset distorts the main UV (and Add / Flare UVs when toggled).
// The main V is shaken by a vibration term that flips sign across the beam (1 - 2v).
// Main G / A, plus the smoothed _AddTex.g and _FlareTex.g, are masked by _MaskTex.g;
// that scalar drives both the colour (vertex RGB) and alpha. Alpha is further cut by
// _AddTex.g + _Cut. The gradation lerps _MainColor -> _SubColor (RGB only).
// ShadowCaster discards where alpha < saturate(_AddTex.g + _Cut) * _CutShadow.
//
// NOT-IMPLEMENTED: FOG_LINEAR (client height/dim fog off _Global_Fog* globals only the game sets).
// DEBUG_DISPLAY.
Shader "MMN/FX/Amplify shader/FX_Beam"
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
        [Header(MainTexture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        [Toggle] _Use_G_Channel_Alpha ("Use_G_Channel_Alpha", Float) = 0
        [Space(10)] _Main_U_Speed ("Main_U_Speed", Float) = 0
        _Main_V_Speed ("Main_V_Speed", Float) = 0
        [Header(Vibration)] [Space()] _Vibration_Intensity ("Vibration_Intensity", Float) = 0.1
        _Vibration_Bound ("Vibration_Bound", Float) = 10
        _Vibration_Period ("Vibration_Period", Range(0, 60)) = 30
        [Header(MaskTexture)] [Space()] _MaskTex ("MaskTex", 2D) = "white" {}
        [Space()] _Mask_U_Speed ("Mask_U_Speed", Float) = 0
        _Mask_V_Speed ("Mask_V_Speed", Float) = 0
        _Mask_U_Offset ("Mask_U_Offset", Float) = 0
        _Mask_V_Offset ("Mask_V_Offset", Float) = 0
        [Header(NoiseTexture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        _Distortion_Offset ("Distortion_Offset", Float) = 0
        _Distortion_Intensity ("Distortion_Intensity", Float) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        [Space()] _Noise_U_Speed ("Noise_U_Speed", Float) = 0
        _Noise_V_Speed ("Noise_V_Speed", Float) = 0
        [Header(AddTexture)] [Space()] _AddTex ("AddTex", 2D) = "white" {}
        [Toggle] _Use_Noise_AddTex ("Use_Noise_AddTex", Float) = 0
        [Space()] _Add_U_Speed ("Add_U_Speed", Float) = 0
        _Add_V_Speed ("Add_V_Speed", Float) = 0
        [Space()] _Add_Intensity ("Add_Intensity", Float) = 0
        _Add_Cut ("Add_Cut", Range(-1, 1)) = 0
        _AddSmooth ("AddSmooth", Float) = 1
        [Header(FlareTexture)] [Space()] _FlareTex ("FlareTex", 2D) = "white" {}
        _EffectAlpha ("EffectAlpha", Float) = 1
        [Toggle] _Use_Noise_FlareTex ("Use_Noise_FlareTex", Float) = 0
        [Space()] _Flare_U_Speed ("Flare_U_Speed", Float) = 0
        _Flare_V_Speed ("Flare_V_Speed", Float) = 0
        _Flare_Intensity ("Flare_Intensity", Float) = 0
        [Enum(Alpha,0,UV,1)] [Header(Color)] [Space()] _ColorGradation ("Color Gradation", Float) = 0
        _MainColor ("Main Color", Color) = (1,1,1,1)
        _SubColor ("Sub Color", Color) = (1,1,1,1)
        [Space(5)] _Color_Offset ("Color_Offset", Float) = 0
        _Color_Range ("Color_Range", Float) = 1
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        _Intensity_Alpha ("Intensity_Alpha", Float) = 1
        _Cut ("Cut", Range(-1, 1)) = 1
        _CutShadow ("Cut Shadow", Range(0, 1)) = 1
        [Enum(UnityEngine.Rendering.BlendMode)] [Header(Rendering Options)] [Space()] _BlendSrc ("Blend Src", Float) = 5
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendSrcA ("Blend Src Alpha", Float) = 1
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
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
            float4 _NearPlaneAlphaEdge;
            float4 _MaskTex_ST;
            float4 _FlareTex_ST;
            float4 _AddTex_ST;
            float4 _NoiseTex_ST;
            half4 _SubColor;
            half4 _MainColor;
            float4 _MainTex_ST;
            float4 _NearPlaneDirectionValue;
            half4 _EmissionColor;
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
            float _Main_U_Speed;
            float _Main_V_Speed;
            float _Vibration_Intensity;
            float _Vibration_Bound;
            float _Vibration_Period;
            float _Mask_U_Speed;
            float _Mask_V_Speed;
            float _Mask_U_Offset;
            float _Mask_V_Offset;
            float _Distortion_Offset;
            float _Distortion_Intensity;
            half _ZTest;
            float _Noise_U_Speed;
            float _Noise_V_Speed;
            half _Use_Noise_AddTex;
            float _Add_U_Speed;
            float _Add_V_Speed;
            half _Add_Intensity;
            half _Add_Cut;
            half _AddSmooth;
            half _EffectAlpha;
            half _Use_Noise_FlareTex;
            float _Flare_U_Speed;
            float _Flare_V_Speed;
            half _Flare_Intensity;
            half _ColorGradation;
            half _Color_Offset;
            half _Color_Range;
            half _Intensity_Color;
            half _Intensity_Alpha;
            half _Cut;
            half _CutShadow;
            half _BlendSrc;
            half _BlendDst;
            half _BlendSrcA;
            half _CullMode;
        CBUFFER_END

        TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
        TEXTURE2D(_MaskTex); SAMPLER(sampler_MaskTex);
        TEXTURE2D(_NoiseTex); SAMPLER(sampler_NoiseTex);
        TEXTURE2D(_AddTex); SAMPLER(sampler_AddTex);
        TEXTURE2D(_FlareTex); SAMPLER(sampler_FlareTex);

        struct BeamSample
        {
            half shape;     // masked main + add + flare, before vertex alpha
            half addCut;    // _AddTex.g + _Cut
        };

        BeamSample Beam_Sample(float2 uv)
        {
            float fxTime = frac(_TimeParameters.x * 0.001) * 1000.0;

            float2 noiseUV = uv * _NoiseTex_ST.xy + _NoiseTex_ST.zw
                           + fxTime * float2(_Noise_U_Speed, _Noise_V_Speed);
            float distortion = (SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, noiseUV).g - _Distortion_Offset)
                             * _Distortion_Intensity;

            float wave = max(sin(fmod(-1600.0 * fxTime, 1.0) * 12.5 + uv.x * _Vibration_Bound), 0.0);
            float pulse = cos(fxTime * _Vibration_Period) * cos(fxTime * _Vibration_Period * 0.5);
            float vibration = (wave + pulse) * _Vibration_Intensity;

            float2 mainUV = uv * _MainTex_ST.xy + _MainTex_ST.zw + distortion;
            mainUV.y += vibration * (1.0 - 2.0 * uv.y);
            mainUV += _Time.y * float2(_Main_U_Speed, _Main_V_Speed);
            half2 mainGA = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV).ga;

            float2 addUV = uv * _AddTex_ST.xy + _AddTex_ST.zw + _Use_Noise_AddTex * distortion
                         + fxTime * float2(_Add_U_Speed, _Add_V_Speed);
            half add = SAMPLE_TEXTURE2D(_AddTex, sampler_AddTex, addUV).g;

            float2 flareUV = uv * _FlareTex_ST.xy + _FlareTex_ST.zw + _Use_Noise_FlareTex * distortion
                           + fxTime * float2(_Flare_U_Speed, _Flare_V_Speed);
            half flare = SAMPLE_TEXTURE2D(_FlareTex, sampler_FlareTex, flareUV).g;

            float2 maskUV = uv * _MaskTex_ST.xy + _MaskTex_ST.zw + float2(_Mask_U_Offset, _Mask_V_Offset)
                          + fxTime * float2(_Mask_U_Speed, _Mask_V_Speed);
            half mask = SAMPLE_TEXTURE2D(_MaskTex, sampler_MaskTex, maskUV).g;

            half2 layered = mainGA + saturate((add + _Add_Cut) * _AddSmooth) * _Add_Intensity
                          + flare * _Flare_Intensity;

            BeamSample s;
            s.shape = lerp(layered.y, layered.x, _Use_G_Channel_Alpha) * mask;
            s.addCut = add + _Cut;
            return s;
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
                BeamSample s = Beam_Sample(i.uv);

                half gradeSrc = lerp(s.shape, (half)i.uv.x, _ColorGradation);
                half grade = saturate((gradeSrc + _Color_Offset) * _Color_Range);
                half3 tint = lerp(_MainColor.rgb, _SubColor.rgb, grade);
                half3 color = i.color.rgb * _Intensity_Color * s.shape * tint;

                half alpha = saturate(s.addCut * s.shape * i.color.a * _Intensity_Alpha) * saturate(_EffectAlpha);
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
                BeamSample s = Beam_Sample(i.uv);
                half alpha = saturate(s.addCut * s.shape * i.color.a * _Intensity_Alpha) * saturate(_EffectAlpha);
                clip(alpha - saturate(s.addCut) * _CutShadow);
                return 0;
            }
            ENDHLSL
        }
    }
    FallBack Off
}
