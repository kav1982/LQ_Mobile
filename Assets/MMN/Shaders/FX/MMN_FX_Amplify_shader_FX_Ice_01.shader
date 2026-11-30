// Recreation of the shipped MMN/FX/Amplify shader/FX_Ice_01.
//
// Properties, tags and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Ice_01.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/Starter/0011.blob chunk 79 into
// _re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Ice_01.asm.txt.
//
// Opaque ice body: _NoiseTex.g grades _Base_Color -> _Sub_Color, a fresnel rim lerps to
// _RimColor, _MainTex.g lerps to _MainColor, and vertex alpha lerps from vertex colour to
// the result. _EffectAlpha fades the mesh out through a 4x4 ordered-dither discard.
//
// NOT-IMPLEMENTED: FOG_LINEAR (client height/dim fog off _Global_Fog* globals only the game sets).
// DEBUG_DISPLAY.
Shader "MMN/FX/Amplify shader/FX_Ice_01"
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
        [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        _MainColor ("Main Color", Color) = (1,1,1,0)
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        [Header(Color)] [Space()] _Base_Color ("Base_Color", Color) = (1,1,1,0)
        _Sub_Color ("Sub_Color", Color) = (1,1,1,0)
        _Color_Range ("Color_Range", Float) = 1
        _EffectAlpha ("EffectAlpha", Float) = 1
        _Color_Offset ("Color_Offset", Float) = 0
        [Header(Rim Light)] [Space()] _RimColor ("Rim Color", Color) = (1,1,1,0)
        _RimPower ("Rim Power", Float) = 1
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        _texcoord ("", 2D) = "white" {}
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
            float4 _MainTex_ST;
            float4 _NoiseTex_ST;
            float4 _texcoord_ST;
            half4 _EmissionColor;
            float4 _NearPlaneAlphaEdge;
            float4 _NearPlaneDirectionValue;
            half4 _MainColor;
            half4 _Base_Color;
            half4 _Sub_Color;
            half4 _RimColor;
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
            half _Color_Range;
            half _EffectAlpha;
            half _Color_Offset;
            half _RimPower;
            half _CullMode;
            half _Intensity_Color;
            half _ZTest;
        CBUFFER_END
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
            TEXTURE2D(_NoiseTex); SAMPLER(sampler_NoiseTex);

            // (n+1)/16 ordered dither for the _EffectAlpha fade. Not the n/17 table that
            // MMN_NearPlaneFade uses; the shipped program embeds both side by side.
            static const float Ice_Bayer4x4[16] =
            {
                1.0, 9.0, 3.0, 11.0,
                13.0, 5.0, 15.0, 7.0,
                4.0, 12.0, 2.0, 10.0,
                16.0, 8.0, 14.0, 6.0
            };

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
                float3 normalWS : TEXCOORD3;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                VertexPositionInputs positions = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = positions.positionCS;
                o.positionWS = positions.positionWS;
                o.screenPos = positions.positionNDC;
                o.normalWS = TransformObjectToWorldNormal(v.normalOS);
                o.uv = v.uv0.xy;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float2 noiseUV = i.uv * _NoiseTex_ST.xy + _NoiseTex_ST.zw;
                half noise = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, noiseUV).g;
                half grade = saturate(_Color_Range * noise + _Color_Offset) * _Sub_Color.a;
                half3 color = lerp(_Base_Color.rgb, _Sub_Color.rgb, grade);

                float3 viewDir = _WorldSpaceCameraPos - i.positionWS;
                float viewDist2 = dot(viewDir, viewDir);
                half ndotv = dot(normalize(i.normalWS), viewDir * rsqrt(max(viewDist2, 0.0)));
                half rim = min(pow(max(1.0h - ndotv, 0.0h), _RimPower), 1.0h) * _RimColor.a * i.color.a;
                color = lerp(color, _RimColor.rgb, rim);

                float2 mainUV = i.uv * _MainTex_ST.xy + _MainTex_ST.zw;
                half mainMask = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV).g * _MainColor.a;
                color = lerp(color, _MainColor.rgb, mainMask);
                color = lerp(i.color.rgb, color, i.color.a);

                float2 pixel = i.screenPos.xy / i.screenPos.w * _ScreenParams.xy;
                pixel.y = _ProjectionParams.x < 0.0 ? _ScreenParams.y - pixel.y : pixel.y;
                int2 cell = (int2)(frac(pixel * 0.25) * 4.0);
                float threshold = Ice_Bayer4x4[cell.x + (cell.y << 2)] * 0.0625;
                clip(min(saturate(_EffectAlpha) * 1.00001, 1.0) >= threshold ? 1.0 : -1.0);

                color *= _Intensity_Color;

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
            };

            float4 vert(Attributes v) : SV_POSITION
            {
                float3 positionWS = TransformObjectToWorld(v.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(v.normalOS);
                #if defined(_CASTING_PUNCTUAL_LIGHT_SHADOW)
                float3 lightDir = normalize(_LightPosition - positionWS);
                #else
                float3 lightDir = _LightDirection;
                #endif
                float4 positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, lightDir));
                #if UNITY_REVERSED_Z
                positionCS.z = min(positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #else
                positionCS.z = max(positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #endif
                return positionCS;
            }

            half4 frag() : SV_Target
            {
                return 0;
            }
            ENDHLSL
        }
    }
    FallBack Off
}
