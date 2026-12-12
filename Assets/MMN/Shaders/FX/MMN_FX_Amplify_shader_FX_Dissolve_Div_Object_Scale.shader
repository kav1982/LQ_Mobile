// Recreation of the shipped MMN/FX/Amplify shader/FX_Dissolve_Div_Object_Scale.
//
// Properties follow the extracted contract
// (Contracts/Original/MMN_FX_Amplify_shader_FX_Dissolve_Div_Object_Scale.contract.json).
// Tags, render states and maths are read from the shader in
// AssetPackages/0687.blob chunk 142; its D3D11 bytecode is dumped into
// _re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Dissolve_Div_Object_Scale.asm.txt.
//
// Same boss-arena wall as FX_BossArea_01: it bulges towards the player (_Global_pos) within
// _Radius and fades out with distance from the player or from _WorldPivotAndRadius. Outside
// the game _Global_pos is the origin, so the bulge and fade are measured from there.
// NoiseTex and AddNoiseTex UVs are tiled by _SequenceX/Y and wrapped with frac before the
// scroll; AddNoiseTex is also scaled by the object's X / Y axis lengths.
// TEXCOORD0.z = Custom1.x dissolve (+ _DefaultValues), TEXCOORD0.w = Custom1.y distortion
// power. Colour gradation reads the dissolved alpha, or frac(U * _SequenceX) when
// _ColorGradation = UV. _EffectAlpha multiplies alpha after the mode transition.
// All three textures are sampled without _GlobalMipBias, hence PLATFORM_SAMPLE_TEXTURE2D.
//
// The shipped pass blends alpha with [_BlendSrcA] [_BlendDst]; _BlendSrcA is not in the
// contract, so alpha uses [_BlendSrc] like the other recreated Amplify shaders.
//
// NOT-IMPLEMENTED: FOG_LINEAR (_FogReceive has no effect). DEBUG_DISPLAY.
Shader "MMN/FX/Amplify shader/FX_Dissolve_Div_Object_Scale"
{
    Properties
    {
        _EmissionColor ("Emission Color", Color) = (1,1,1,1)
        _AlphaCutoff ("Alpha Cutoff ", Range(0, 1)) = 0.5
        _WorldPivotAndRadius ("경계의 월드 피벗(xyz)과 반지름(w)", Vector) = (0,0,0,25)
        [Toggle] _IsWorldPivot ("월드 피벗 기준으로 사라지게 합니까?", Float) = 0
        _MinimumAlpha ("알파의 최솟값", Range(0, 1)) = 0
        _DistanceBias ("멀리있으면 사라지는 거리 (미터 단위 m 기준)", Range(0, 100)) = 20
        _Radius ("버텍스 밀기의 범위", Range(0, 10)) = 1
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
        [Toggle( _RAYCAST_ON )] _Raycast ("_Raycast", Float) = 1
        _NearPlaneDirectionValue ("nearPlaneDirectionValue", Vector) = (0,0.5,0,0)
        [Header(Custom.1.x     Dissolve)] [Header(Custom.1.y     Distortion Power)] [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        [Toggle] _Use_G_Channel_Alpha ("Use_G_Channel_Alpha", Float) = 0
        _SequenceX ("Sequence X", Float) = 1
        _SequenceY ("Sequence Y", Float) = 1
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        _Noise_X_Speed ("Noise_X_Speed", Float) = 1
        _Noise_Y_Speed ("Noise_Y_Speed", Float) = 1
        [Space(10)] _Distortion_Offset ("Distortion_Offset", Float) = -0.5
        [Header(Distortion)] [Space()] _Distortion_X_Power ("Distortion_X_Power", Float) = 1
        _Distortion_Y_Power ("Distortion_Y_Power", Float) = 1
        [Header(AddNoise Texture)] [Space()] _AddNoiseTex ("AddNoiseTex", 2D) = "white" {}
        _AddNoise_X_Speed ("AddNoise_X_Speed", Float) = 1
        _AddNoise_Y_Speed ("AddNoise_Y_Speed", Float) = 1
        _DefaultValues ("Default Values", Float) = 0
        [Enum(Alpha,0,UV,1)] [Header(Color)] [Space()] _ColorGradation ("Color Gradation", Float) = 0
        _MainColor ("Main Color", Color) = (0.501961,0.501961,0.501961,1)
        _SubColor ("Sub Color", Color) = (1,1,1,1)
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        [Space(5)] _Color_Offset ("Color_Offset", Float) = 0
        _EffectAlpha ("EffectAlpha", Float) = 1
        _Color_Range ("Color_Range", Float) = 1
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        _Intensity_Alpha ("Intensity_Alpha", Float) = 1
        [Enum(UnityEngine.Rendering.BlendMode)] [Header(Rendering Options)] [Space()] _BlendSrc ("Blend Src", Float) = 5
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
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
        LOD 100

        Pass
        {
            // No LightMode tag in the shipped pass, so URP draws it as SRPDefaultUnlit.
            Name "Unlit"
            Blend [_BlendSrc] [_BlendDst]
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

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "../Include/MMN_FX_Common.hlsl"

            TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
            TEXTURE2D(_NoiseTex); SAMPLER(sampler_NoiseTex);
            TEXTURE2D(_AddNoiseTex); SAMPLER(sampler_AddNoiseTex);

            // Client player-position global. Unset it stays at the origin.
            float4 _Global_pos;

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                float4 _NoiseTex_ST;
                float4 _AddNoiseTex_ST;
                float4 _EmissionColor;
                float _AlphaCutoff;
                float4 _WorldPivotAndRadius;
                float _IsWorldPivot;
                float _MinimumAlpha;
                float _DistanceBias;
                float _Radius;
                float _Mode;
                float _TransitionValue;
                float _SpawnTransition;
                float _RaycastHarftoneClip;
                float _RaycastMinimumAlpha;
                float _NearPlaneAlpha;
                float4 _NearPlaneAlphaEdge;
                float _NearPlaneInvertDistance;
                float _NearPlaneDirectionMode;
                float _NearPlaneDitherMode;
                float _LightReceive;
                float _LightRatio;
                float _SoftParticle;
                float _SoftParticleNearFadeDistance;
                float _SoftParticleFarFadeDistance;
                float _FogReceive;
                float _SoftParticleFadeOutRange;
                float _Raycast;
                float4 _NearPlaneDirectionValue;
                float _Use_G_Channel_Alpha;
                float _SequenceX;
                float _SequenceY;
                float _Noise_X_Speed;
                float _Noise_Y_Speed;
                float _Distortion_Offset;
                float _Distortion_X_Power;
                float _Distortion_Y_Power;
                float _AddNoise_X_Speed;
                float _AddNoise_Y_Speed;
                float _DefaultValues;
                float _ColorGradation;
                float4 _MainColor;
                float4 _SubColor;
                float _ZTest;
                float _Color_Offset;
                float _EffectAlpha;
                float _Color_Range;
                float _Intensity_Color;
                float _Intensity_Alpha;
                float _BlendSrc;
                float _BlendDst;
                float _CullMode;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float4 uv0 : TEXCOORD0;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float4 uv0 : TEXCOORD0;
                float4 screenPos : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float4 color : COLOR;
            };

            float3 ObjectAxisScale()
            {
                return float3(length(UNITY_MATRIX_M._m00_m01_m02),
                              length(UNITY_MATRIX_M._m10_m11_m12),
                              length(UNITY_MATRIX_M._m20_m21_m22));
            }

            Varyings vert(Attributes v)
            {
                // Vertices within _Radius of the player bulge towards them along a half sine,
                // zero at 5% of the radius and at the rim.
                float3 playerWS = _Global_pos.xyz + float3(0.0, 0.9, 0.0);
                float dist = length(playerWS - TransformObjectToWorld(v.positionOS.xyz));
                float bulge = dist > _Radius * 0.05
                            ? sin(saturate((dist - _Radius * 0.05) / (_Radius * 0.95)) * PI) : 0.0;
                float3 playerOS = TransformWorldToObject(playerWS);
                float3 toward = normalize(playerOS * float3(1.0, 0.5, 1.0) - v.positionOS.xyz * float3(1.0, 0.5, 1.0));
                float3 positionOS = v.positionOS.xyz + toward * bulge / ObjectAxisScale();

                Varyings o = (Varyings)0;
                VertexPositionInputs positions = GetVertexPositionInputs(positionOS);
                o.positionCS = positions.positionCS;
                o.positionWS = positions.positionWS;
                o.screenPos = positions.positionNDC;
                o.uv0 = v.uv0;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float t = MMN_FxTime();
                float2 sequence = float2(_SequenceX, _SequenceY);

                float2 addUV = (i.uv0.xy * _AddNoiseTex_ST.xy + _AddNoiseTex_ST.zw) * sequence
                             * ObjectAxisScale().xy;
                addUV = frac(addUV) + t * float2(_AddNoise_X_Speed, _AddNoise_Y_Speed);
                half addNoise = PLATFORM_SAMPLE_TEXTURE2D(_AddNoiseTex, sampler_AddNoiseTex, addUV).g;

                float2 noiseUV = frac((i.uv0.xy * _NoiseTex_ST.xy + _NoiseTex_ST.zw) * sequence)
                               + t * float2(_Noise_X_Speed, _Noise_Y_Speed);
                half noise = PLATFORM_SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, noiseUV).g;

                float2 mainUV = i.uv0.xy * _MainTex_ST.xy + _MainTex_ST.zw
                              + (noise + _Distortion_Offset)
                              * float2(_Distortion_X_Power, _Distortion_Y_Power) * saturate(i.uv0.w);
                half4 mainTex = PLATFORM_SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV);

                half shape = lerp(addNoise * mainTex.a, addNoise * mainTex.g, _Use_G_Channel_Alpha);
                half threshold = saturate((half)i.uv0.z + _DefaultValues);
                half mask = shape - threshold;

                half gradeSrc = lerp(mask, (half)frac(i.uv0.x * _SequenceX), _ColorGradation);
                half grade = saturate((gradeSrc + _Color_Offset) * _Color_Range);
                half4 tint = lerp(_SubColor, _MainColor, grade);
                half3 color = lerp(mainTex.rgb * tint.rgb, tint.rgb, _Use_G_Channel_Alpha)
                            * _Intensity_Color * i.color.rgb;

                // Fades past 5 m from the player, or with _IsWorldPivot once the player's ground
                // distance from the pivot passes _WorldPivotAndRadius.w.
                float playerDist = length(i.positionWS - _Global_pos.xyz);
                float pivotDist = length(_Global_pos.xz - _WorldPivotAndRadius.xz);
                float areaDist = lerp(playerDist, pivotDist, _IsWorldPivot);
                float areaRadius = lerp(5.0, _WorldPivotAndRadius.w, _IsWorldPivot);
                half area = max(1.0 - saturate((areaDist - areaRadius) / (_DistanceBias + 0.01)), _MinimumAlpha);
                area = lerp(area, 1.0h, (half)unity_OrthoParams.w);

                half alpha = saturate(saturate(mask / (1.0001h - threshold) * _Intensity_Alpha)
                                      * tint.a * i.color.a * area);

                alpha *= MMN_NearPlaneFade(i.positionWS, i.screenPos, _NearPlaneAlpha,
                                           _NearPlaneAlphaEdge, _NearPlaneInvertDistance,
                                           _NearPlaneDirectionMode, _NearPlaneDirectionValue,
                                           _RaycastMinimumAlpha, _NearPlaneDitherMode);
                #ifdef _RAYCAST_ON
                    alpha *= saturate(max(1.0h - _RaycastHarftoneClip, _RaycastMinimumAlpha));
                #endif
                color = MMN_LightReceive(color, _LightReceive, _LightRatio);
                alpha *= MMN_SoftParticleFade(i.screenPos, _SoftParticle,
                                              _SoftParticleNearFadeDistance,
                                              _SoftParticleFarFadeDistance,
                                              _SoftParticleFadeOutRange);

                MMN_ApplyModeTransition(color, alpha, _Mode, _TransitionValue, _SpawnTransition);
                alpha *= saturate(_EffectAlpha);
                return half4(color, alpha);
            }
            ENDHLSL
        }
    }
    FallBack Off
}
