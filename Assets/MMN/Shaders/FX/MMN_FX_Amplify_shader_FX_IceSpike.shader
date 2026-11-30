// Recreation of the shipped MMN/FX/Amplify shader/FX_IceSpike.
//
// Properties, tags and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_IceSpike.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/0364.blob chunk 415 into
// _re_work/shader_contracts/MMN_FX_Amplify_shader_FX_IceSpike.asm.txt.
//
// Curved path: the azimuth of the vertex around _WorldPivot (atan2(x, z) in world XZ) drives
// a rotation of object XY by sin(azimuth * _CurveCount) * _Rotation turns, plus _Offset on
// object X; the rotated vertex then rises in world Y by
// sin(azimuth' * _CurveCount) * _CurveIntensity / (_CurveCount * 0.5 + 1).
// Colour is MainTex * vertex RGB * _Intensity_Color plus a rim from the raw object-space
// normal against the world view direction, dimmed to 50% as _EffectAlpha falls to 0.
// _EffectAlpha also fades the mesh out through a 4x4 ordered-dither discard keyed on the
// undeformed vertex's screen position.
//
// NOT-IMPLEMENTED: FOG_LINEAR (client height/dim fog off _Global_Fog* globals only the game sets).
// DEBUG_DISPLAY.
Shader "MMN/FX/Amplify shader/FX_IceSpike"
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
        _WorldPivot ("_WorldPivot", Vector) = (0,0,0,0)
        [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        [Header(Rim Light)] [Space()] _RimColor ("Rim Color", Color) = (1,1,1,0)
        _RimPower1 ("Rim Power", Float) = 1
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        [IntRange] [Header(Curved Path)] [Space()] _CurveCount ("Curve Count", Range(0, 10)) = 1
        _CurveIntensity ("Curve Intensity", Range(0, 1)) = 0
        _Rotation ("Curve Rotation", Range(0, 0.1)) = 0
        _Offset ("Offset to X axis", Range(-1, 1)) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        _EffectAlpha ("EffectAlpha", Float) = 1
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
    }

    SubShader
    {
        Tags
        {
            "Queue" = "Geometry"
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
        }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        CBUFFER_START(UnityPerMaterial)
            float4 _NearPlaneAlphaEdge;
            float4 _WorldPivot;
            half4 _RimColor;
            float4 _NearPlaneDirectionValue;
            float4 _MainTex_ST;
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
            half _RimPower1;
            half _Intensity_Color;
            float _CurveCount;
            float _CurveIntensity;
            float _Rotation;
            float _Offset;
            half _ZTest;
            half _EffectAlpha;
            half _CullMode;
        CBUFFER_END

        // (n+1)/16 ordered dither for the _EffectAlpha fade. Not the n/17 table that
        // MMN_NearPlaneFade uses; the shipped program embeds both side by side.
        static const float IceSpike_Bayer4x4[16] =
        {
            1.0, 9.0, 3.0, 11.0,
            13.0, 5.0, 15.0, 7.0,
            4.0, 12.0, 2.0, 10.0,
            16.0, 8.0, 14.0, 6.0
        };

        float IceSpike_Azimuth(float3 positionWS)
        {
            float2 d = positionWS.xz - _WorldPivot.xz;
            return atan2(d.x, d.y);
        }

        float3 IceSpike_CurvedPositionWS(float3 positionOS)
        {
            float turn = sin(IceSpike_Azimuth(TransformObjectToWorld(positionOS)) * _CurveCount)
                       * _Rotation * TWO_PI;
            float s, c;
            sincos(turn, s, c);
            float3 rotatedOS = float3(positionOS.x * c + positionOS.y * s + _Offset,
                                      positionOS.y * c - positionOS.x * s,
                                      positionOS.z);
            float3 positionWS = TransformObjectToWorld(rotatedOS);
            positionWS.y += sin(IceSpike_Azimuth(positionWS) * _CurveCount)
                          * _CurveIntensity / (_CurveCount * 0.5 + 1.0);
            return positionWS;
        }

        void IceSpike_EffectAlphaClip(float4 screenPos)
        {
            float2 pixel = screenPos.xy / screenPos.w * _ScreenParams.xy;
            pixel.y = _ProjectionParams.x < 0.0 ? _ScreenParams.y - pixel.y : pixel.y;
            int2 cell = (int2)(fmod(pixel * 0.25, 1.0) * 4.0);
            float threshold = IceSpike_Bayer4x4[cell.x + (cell.y << 2)] * 0.0625;
            clip(min(saturate(_EffectAlpha) * 1.00001, 1.0) >= threshold ? 1.0 : -1.0);
        }
        ENDHLSL

        Pass
        {
            Name "Unlit"
            Blend One Zero
            BlendOp Add
            ZWrite On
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

            TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);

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
                float4 screenPos : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float3 normalOS : TEXCOORD3;
                float4 restScreenPos : TEXCOORD4;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                o.positionWS = IceSpike_CurvedPositionWS(v.positionOS.xyz);
                o.positionCS = TransformWorldToHClip(o.positionWS);
                o.screenPos = ComputeScreenPos(o.positionCS);
                o.restScreenPos = ComputeScreenPos(TransformObjectToHClip(v.positionOS.xyz));
                o.normalOS = v.normalOS;
                o.uv = v.uv0.xy;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                IceSpike_EffectAlphaClip(i.restScreenPos);

                float3 viewDir = normalize(_WorldSpaceCameraPos - i.positionWS);
                half ndotv = saturate(dot(i.normalOS, viewDir));
                half rim = min(pow(1.0h - ndotv, _RimPower1), 1.0h) * i.color.a;

                half3 mainRgb = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv).rgb * i.color.rgb;
                half3 color = (mainRgb * _Intensity_Color + rim * _RimColor.rgb)
                            * (saturate(_EffectAlpha) * 0.5h + 0.5h);

                half alpha = MMN_NearPlaneFade(i.positionWS, i.screenPos, _NearPlaneAlpha,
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
            #include "../Include/MMN_FX_Common.hlsl"

            float3 _LightDirection;
            float3 _LightPosition;

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float4 restScreenPos : TEXCOORD1;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                float3 positionWS = IceSpike_CurvedPositionWS(v.positionOS.xyz);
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
                o.positionWS = TransformObjectToWorld(v.positionOS.xyz);
                o.restScreenPos = ComputeScreenPos(TransformObjectToHClip(v.positionOS.xyz));
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                IceSpike_EffectAlphaClip(i.restScreenPos);
                // Only the dither branch matters here: it discards inside MMN_NearPlaneFade.
                MMN_NearPlaneFade(i.positionWS, i.restScreenPos, _NearPlaneAlpha,
                                  _NearPlaneAlphaEdge, _NearPlaneInvertDistance,
                                  _NearPlaneDirectionMode, _NearPlaneDirectionValue,
                                  _RaycastMinimumAlpha, _NearPlaneDitherMode);
                return 0;
            }
            ENDHLSL
        }
    }
    FallBack Off
}
