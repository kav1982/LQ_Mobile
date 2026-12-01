// Recreation of the shipped MMN/FX/Amplify shader/FX_BossArea_01.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_BossArea_01.contract.json).
// The maths is transcribed from the shipped D3D11 bytecode
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_BossArea_01.asm.txt, dumped from
// AssetPackages/Starter/0023.blob chunk 11 after the November repack).
// The boss-arena wall: it bulges towards the player (_Global_pos) within _Radius and fades out
// with distance from the player or from _WorldPivotAndRadius. Outside the game _Global_pos is
// the origin, so the bulge and fade are measured from there. There is no _EffectAlpha.
//
// NOT-IMPLEMENTED: the FOG_LINEAR variant (client fog globals divide by zero when unset).
// NOT-IMPLEMENTED: the DEBUG_DISPLAY variant (URP rendering debugger only).
// NOT-IMPLEMENTED: _AlphaCutoff and _EmissionColor. Both are in the property block but no
//                  shipped variant reads them; the pass blends and never clips.
Shader "MMN/FX/Amplify shader/FX_BossArea_01"
{
    Properties
    {
        _EmissionColor ("Emission Color", Color) = (1,1,1,1)
        _AlphaCutoff ("Alpha Cutoff ", Range(0, 1)) = 0.5
        _WorldPivotAndRadius ("경계의 월드 피벗(xyz)과 반지름(w)", Vector) = (0,0,0,25)
        [ToggleUI] _IsWorldPivot ("월드 피벗 기준으로 사라지게 합니까?", Float) = 0
        _MinimumAlpha ("알파의 최솟값", Range(0, 1)) = 0
        _DistanceBias ("멀리있으면 사라지는 거리 (미터 단위 m 기준)", Range(0, 100)) = 20
        _Radius ("버텍스 밀기의 범위", Range(0, 10)) = 10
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
        [Header(tcd0.z     Dissolve)] [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        [ToggleUI] _Use_G_Channel_Alpha ("Use_G_Channel_Alpha", Float) = 0
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        _Noise_X_Speed ("Noise_X_Speed", Float) = 1
        _Noise_Y_Speed ("Noise_Y_Speed", Float) = 1
        [Header(Distortion)] [Space()] _Distortion_X_Power ("Distortion_X_Power", Float) = 1
        _Distortion_Y_Power ("Distortion_Y_Power", Float) = 1
        [Space(10)] _Distortion_Offset ("Distortion_Offset", Float) = -0.5
        [Header(AddNoise Texture)] [Space()] _AddNoiseTex ("AddNoiseTex", 2D) = "white" {}
        _AddNoise_X_Speed ("AddNoise_X_Speed", Float) = 1
        _AddNoise_Y_Speed ("AddNoise_Y_Speed", Float) = 1
        _DefaultValues ("Default Values", Float) = 0
        _Noise_UV_pow ("Noise_UV_pow", Float) = 2
        [Enum(Alpha,0,UV,1)] [Header(Color)] [Space()] _ColorGradation ("Color Gradation", Float) = 0
        _MainColor ("Main Color", Color) = (0.501961,0.501961,0.501961,1)
        _SubColor ("Sub Color", Color) = (1,1,1,1)
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        [Space(5)] _Color_Offset ("Color_Offset", Float) = 0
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

        Pass
        {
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
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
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
                float _Noise_X_Speed;
                float _Noise_Y_Speed;
                float _Distortion_X_Power;
                float _Distortion_Y_Power;
                float _Distortion_Offset;
                float _AddNoise_X_Speed;
                float _AddNoise_Y_Speed;
                float _DefaultValues;
                float _Noise_UV_pow;
                float _ColorGradation;
                float4 _MainColor;
                float4 _SubColor;
                float _ZTest;
                float _Color_Offset;
                float _Color_Range;
                float _Intensity_Color;
                float _Intensity_Alpha;
                float _BlendSrc;
                float _BlendDst;
                float _CullMode;
            CBUFFER_END

            struct Attributes { float4 positionOS : POSITION; float4 uv0 : TEXCOORD0; float4 color : COLOR; };
            struct Varyings { float4 positionCS : SV_POSITION; float4 uv0 : TEXCOORD0; float4 screenPos : TEXCOORD1; float3 positionWS : TEXCOORD2; float4 color : COLOR; };

            float3 ObjectAxisScale()
            {
                return float3(length(UNITY_MATRIX_M._m00_m10_m20),
                              length(UNITY_MATRIX_M._m01_m11_m21),
                              length(UNITY_MATRIX_M._m02_m12_m22));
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
                VertexPositionInputs p = GetVertexPositionInputs(positionOS);
                o.positionCS = p.positionCS;
                o.positionWS = p.positionWS;
                o.screenPos = p.positionNDC;
                o.uv0 = v.uv0;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float t = MMN_FxTime();
                float3 axisScale = ObjectAxisScale();

                // AddNoise U is a signed power of itself, scaled down to 1% and by the object's
                // X scale; V is scaled by the Y scale. Both are shipped behaviour.
                float2 addBase = i.uv0.xy * _AddNoiseTex_ST.xy + _AddNoiseTex_ST.zw;
                float signedPow = pow(abs(addBase.x), _Noise_UV_pow) * (saturate(ceil(addBase.x)) * 2.0 - 1.0);
                float2 addUV = float2(0.01 * signedPow * axisScale.x, addBase.y * axisScale.y)
                             + t * float2(_AddNoise_X_Speed, _AddNoise_Y_Speed);

                float2 noiseUV = i.uv0.xy * _NoiseTex_ST.xy + _NoiseTex_ST.zw + t * float2(_Noise_X_Speed, _Noise_Y_Speed);
                half4 noise = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, noiseUV);
                addUV += (noise.g + _Distortion_Offset) * float2(_Distortion_X_Power, _Distortion_Y_Power) * saturate(i.uv0.w);
                half addNoise = SAMPLE_TEXTURE2D(_AddNoiseTex, sampler_AddNoiseTex, addUV).g;

                half4 tex = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv0.xy * _MainTex_ST.xy + _MainTex_ST.zw);
                half shape = lerp(addNoise * tex.a * noise.a, addNoise * tex.g, _Use_G_Channel_Alpha);
                half threshold = saturate((half)i.uv0.z + _DefaultValues);
                half dissolved = shape - threshold;

                half gradation = saturate((lerp(dissolved, (half)i.uv0.x, _ColorGradation) + _Color_Offset) * _Color_Range);
                half4 tint = lerp(_SubColor, _MainColor, gradation);
                half3 color = lerp(tex.rgb * tint.rgb, tint.rgb, _Use_G_Channel_Alpha) * _Intensity_Color * i.color.rgb;

                // Fades past 5 m from the player, or with _IsWorldPivot past _WorldPivotAndRadius.w
                // of the pivot's ground distance minus the player's distance.
                float playerDist = length(i.positionWS - _Global_pos.xyz);
                float pivotDist = length(_Global_pos.xz - _WorldPivotAndRadius.xz);
                float areaDist = lerp(playerDist, pivotDist - playerDist, _IsWorldPivot);
                float areaRadius = lerp(5.0, _WorldPivotAndRadius.w, _IsWorldPivot);
                half area = max(1.0 - saturate((areaDist - areaRadius) / (_DistanceBias + 0.01)), _MinimumAlpha);
                area = lerp(area, 1.0h, (half)unity_OrthoParams.w);

                half alpha = saturate(saturate(dissolved / (1.0001h - threshold) * _Intensity_Alpha)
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
                return half4(color, alpha);
            }
            ENDHLSL
        }
    }
    FallBack Off
}
