// Recreation of the shipped MMN/FX/Amplify shader/FX_AlphaTest_01.
//
// Properties, tags and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_AlphaTest_01.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/Starter/0011.blob chunk 55 into
// _re_work/shader_contracts/MMN_FX_Amplify_shader_FX_AlphaTest_01.asm.txt.
//
// TEXCOORD0.z = Custom1.x dissolve, added to _CutOff.
// The cutout noise is a triplanar _NoiseTex.g lookup in object space, weighted by the raw
// object-space normal and scrolled by _Noise_X/Y_Speed; _NoiseTex_ST is not used.
// Pixels within _LineThickness of the cut get _LineColor added. _Face_Alpha picks which
// faces get MainTex.a * _AlphaColor added: 0 both, 1 front only, 2 back only.
// _EffectAlpha fades through a 4x4 ordered-dither discard in both passes.
//
// NOT-IMPLEMENTED: FOG_LINEAR (client height/dim fog off _Global_Fog* globals only the game sets).
// DEBUG_DISPLAY.
Shader "MMN/FX/Amplify shader/FX_AlphaTest_01"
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
        [Toggle( _RAYCAST_ON )] _Raycast ("_Raycast", Float) = 1
        _NearPlaneDirectionValue ("nearPlaneDirectionValue", Vector) = (0,0.5,0,0)
        [Header(Custom1.x     Dissolve)] [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        [Header(Facing Alpha)] [Space()] _AlphaColor ("AlphaColor", Color) = (1,1,1,1)
        [Enum(Default,0,Only Front,1,Only Back,2)] _Face_Alpha ("Face_Alpha", Float) = 0
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        _Noise_X_Speed ("Noise_X_Speed", Float) = 0
        _Noise_Y_Speed ("Noise_Y_Speed", Float) = 0
        _Noise_LocalTiling ("Noise_LocalTiling", Vector) = (1,1,0,0)
        _LineColor ("Line Color", Color) = (1,1,1,0)
        _LineThickness ("Line Thickness", Range(0, 1)) = 0.005
        _CutOff ("CutOff", Range(-1, 2)) = 0
        [Header(Rim Light)] [Space()] _RimColor ("Rim Color", Color) = (1,1,1,0)
        _RimPower ("Rim Power", Float) = 1
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        _EffectAlpha ("EffectAlpha", Float) = 1
    }

    SubShader
    {
        Tags
        {
            "Queue" = "AlphaTest"
            "RenderType" = "TransparentCutout"
            "RenderPipeline" = "UniversalPipeline"
        }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        CBUFFER_START(UnityPerMaterial)
            float4 _MainTex_ST;
            float4 _NoiseTex_ST;
            half4 _EmissionColor;
            float4 _NearPlaneAlphaEdge;
            float4 _NearPlaneDirectionValue;
            half4 _AlphaColor;
            half4 _LineColor;
            half4 _RimColor;
            float4 _Noise_LocalTiling;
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
            half _Face_Alpha;
            float _Noise_X_Speed;
            float _Noise_Y_Speed;
            half _LineThickness;
            half _CutOff;
            half _RimPower;
            half _Intensity_Color;
            half _CullMode;
            half _ZTest;
            half _EffectAlpha;
        CBUFFER_END

        TEXTURE2D(_NoiseTex); SAMPLER(sampler_NoiseTex);

        // (n+1)/16 ordered dither for the _EffectAlpha fade. Not the n/17 table that
        // MMN_NearPlaneFade uses; the shipped program embeds both side by side.
        static const float AlphaTest_Bayer4x4[16] =
        {
            1.0, 9.0, 3.0, 11.0,
            13.0, 5.0, 15.0, 7.0,
            4.0, 12.0, 2.0, 10.0,
            16.0, 8.0, 14.0, 6.0
        };

        half AlphaTest_TriplanarNoise(float3 positionOS, float3 normalOS)
        {
            float time = frac(_TimeParameters.x * 0.001) * 1000.0;
            float2 scroll = time * float2(_Noise_X_Speed, _Noise_Y_Speed);
            float2 tiling = _Noise_LocalTiling.xy;
            half nx = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, tiling * positionOS.zy + scroll).g;
            half ny = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, tiling * positionOS.zx + scroll).g;
            half nz = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, tiling * positionOS.xy + scroll).g;
            float3 w = abs(normalOS);
            return nx * w.x + ny * w.y + nz * w.z;
        }

        void AlphaTest_EffectAlphaClip(float4 screenPos)
        {
            float2 pixel = screenPos.xy / screenPos.w * _ScaledScreenParams.xy;
            pixel.y = _ProjectionParams.x < 0.0 ? _ScaledScreenParams.y - pixel.y : pixel.y;
            int2 cell = (int2)(frac(pixel * 0.25) * 4.0);
            float threshold = AlphaTest_Bayer4x4[cell.x + (cell.y << 2)] * 0.0625;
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
                float3 uv0 : TEXCOORD0;
                float4 screenPos : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float3 positionOS : TEXCOORD3;
                float3 normalOS : TEXCOORD4;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                VertexPositionInputs positions = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = positions.positionCS;
                o.positionWS = positions.positionWS;
                o.screenPos = positions.positionNDC;
                o.positionOS = v.positionOS.xyz;
                o.normalOS = v.normalOS;
                o.uv0 = v.uv0.xyz;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i, bool isFrontFace : SV_IsFrontFace) : SV_Target
            {
                float2 mainUV = i.uv0.xy * _MainTex_ST.xy + _MainTex_ST.zw;
                half4 mainTex = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV);

                half noise = AlphaTest_TriplanarNoise(i.positionOS, i.normalOS);
                half cut = (half)i.uv0.z + _CutOff;
                half edge = i.color.a * noise;
                clip(edge - cut);
                AlphaTest_EffectAlphaClip(i.screenPos);

                half face = isFrontFace ? 1.0h : 1.0h - saturate(_Face_Alpha);
                face += saturate(_Face_Alpha - 1.0h) * (1.0h - 2.0h * face);

                float3 normalWS = normalize(mul((float3x3)GetObjectToWorldMatrix(), i.normalOS));
                float3 viewWS = normalize(_WorldSpaceCameraPos - i.positionWS);
                half rim = min(pow(1.0h - min(abs(dot(normalWS, viewWS)), 1.0h), _RimPower), 1.0h) * i.color.a;

                half3 color = mainTex.rgb * i.color.rgb * _Intensity_Color + rim * _RimColor.rgb;
                color += _LineColor.rgb * (cut >= edge - _LineThickness ? 1.0h : 0.0h);
                color += mainTex.a * face * _AlphaColor.rgb * _AlphaColor.a;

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
                float4 uv0 : TEXCOORD0;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float dissolve : TEXCOORD0;
                float4 screenPos : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float3 positionOS : TEXCOORD3;
                float3 normalOS : TEXCOORD4;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                VertexPositionInputs positions = GetVertexPositionInputs(v.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(v.normalOS);
                #if defined(_CASTING_PUNCTUAL_LIGHT_SHADOW)
                float3 lightDir = normalize(_LightPosition - positions.positionWS);
                #else
                float3 lightDir = _LightDirection;
                #endif
                o.positionCS = TransformWorldToHClip(ApplyShadowBias(positions.positionWS, normalWS, lightDir));
                #if UNITY_REVERSED_Z
                o.positionCS.z = min(o.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #else
                o.positionCS.z = max(o.positionCS.z, UNITY_NEAR_CLIP_VALUE);
                #endif
                o.screenPos = positions.positionNDC;
                o.positionWS = positions.positionWS;
                o.positionOS = v.positionOS.xyz;
                o.normalOS = v.normalOS;
                o.dissolve = v.uv0.z;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                half noise = AlphaTest_TriplanarNoise(i.positionOS, i.normalOS);
                clip(i.color.a * noise - ((half)i.dissolve + _CutOff));
                AlphaTest_EffectAlphaClip(i.screenPos);
                MMN_NearPlaneFade(i.positionWS, i.screenPos, _NearPlaneAlpha,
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
