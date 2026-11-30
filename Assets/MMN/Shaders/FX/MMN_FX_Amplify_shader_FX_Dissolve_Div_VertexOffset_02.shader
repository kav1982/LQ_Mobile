// Recreation of the shipped MMN/FX/Amplify shader/FX_Dissolve_Div_VertexOffset_02.
//
// Properties, tags and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Dissolve_Div_VertexOffset_02.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/0157.blob chunk 57 into
// _re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Dissolve_Div_VertexOffset_02.asm.txt.
//
// TEXCOORD0.z = dissolve. TEXCOORD0.w = vertex-offset power. TEXCOORD1.x = wavelength scale.
// Unlike _01 there is no wave phase offset and no MainTex U offset from custom data.
// Noise dissolve and mask are sampled in G. The G-channel invert and the colour maths run
// on all four channels, so the colour's alpha (main alpha * tint alpha) also scales alpha.
// _MASKTEX is on only when a real mask map is bound (set by FXImporter).
// ShadowCaster clips at alpha 0.05.
//
// NOT-IMPLEMENTED: FOG_LINEAR (client height/dim fog off _Global_Fog* globals only the game sets).
// DEBUG_DISPLAY. Soft-particle fade in the ShadowCaster (the original reads screen position
// from unused mesh texcoords there).
Shader "MMN/FX/Amplify shader/FX_Dissolve_Div_VertexOffset_02"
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
        [Header(tcd0.z     Dissolve)] [Header(tcd0.w     VertexOffset Power)] [Header(tcd1.x      WaveLength Power)] [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        [Toggle] _Use_G_Channel_Alpha ("Use_G_Channel_Alpha", Float) = 0
        _Main_X_Speed ("Main_X_Speed", Float) = 0
        _Main_Y_Speed ("Main_Y_Speed", Float) = 0
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        _Noise_X_Speed ("Noise_X_Speed", Float) = 1
        _Noise_Y_Speed ("Noise_Y_Speed", Float) = 1
        _Twist ("Twist", Float) = 0
        [Header(Mask Texture)] [Space()] _MaskTex ("MaskTex", 2D) = "white" {}
        [Enum(Alpha,0,UV,1)] [Header(Color)] [Space()] _ColorGradation ("Color Gradation", Float) = 0
        _MainColor ("Main Color", Color) = (0.501961,0.501961,0.501961,1)
        _SubColor ("Sub Color", Color) = (1,1,1,1)
        [Space(5)] _Color_Offset ("Color_Offset", Float) = 0
        _Color_Range ("Color_Range", Float) = 1
        [Header(Lerp Color)] [Space()] _LerpColor ("Lerp Color", Color) = (1,1,1,1)
        _LerpColor_Offset ("LerpColor_Offset", Float) = 0
        _LerpColor_Range ("LerpColor_Range", Float) = 1
        [Space()] _LerpColor_Intensity ("LerpColor_Intensity", Float) = 1
        [Header(Vertex Sin Wave)] [Space()] _WaveLength ("WaveLength", Float) = 5
        _WaveSpeed ("WaveSpeed", Float) = 5
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        _Intensity_Alpha ("Intensity_Alpha", Float) = 1
        [Enum(UnityEngine.Rendering.BlendMode)] [Header(Rendering Options)] [Space()] _BlendSrc ("Blend Src", Float) = 5
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendSrcA ("Blend Src Alpha", Float) = 1
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        _EffectAlpha ("EffectAlpha", Float) = 1
        _texcoord ("", 2D) = "white" {}
    }

    SubShader
    {
        LOD 100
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
            float4 _MaskTex_ST;
            float4 _texcoord_ST;
            half4 _EmissionColor;
            float4 _NearPlaneAlphaEdge;
            float4 _NearPlaneDirectionValue;
            half4 _MainColor;
            half4 _SubColor;
            half4 _LerpColor;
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
            float _Main_X_Speed;
            float _Main_Y_Speed;
            float _Noise_X_Speed;
            float _Noise_Y_Speed;
            float _Twist;
            half _ColorGradation;
            half _Color_Offset;
            half _Color_Range;
            half _LerpColor_Offset;
            half _LerpColor_Range;
            half _LerpColor_Intensity;
            float _WaveLength;
            float _WaveSpeed;
            half _Intensity_Color;
            half _Intensity_Alpha;
            half _BlendSrc;
            half _BlendDst;
            half _BlendSrcA;
            half _CullMode;
            half _ZTest;
            half _EffectAlpha;
        CBUFFER_END

        TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
        TEXTURE2D(_NoiseTex); SAMPLER(sampler_NoiseTex);
        TEXTURE2D(_MaskTex); SAMPLER(sampler_MaskTex);

        float VO02_FxTime()
        {
            return frac(_TimeParameters.x * 0.001) * 1000.0;
        }

        float3 VO02_WaveOffset(float3 positionOS, float3 normalOS, float4 uv0, float4 uv1)
        {
            float env = uv0.x * (1.0 - uv0.x);
            float s = sin(VO02_FxTime() * _WaveSpeed + uv0.x * _WaveLength * uv1.x);
            float3 wave = float3(s, s, normalOS.z) * float3(env * 4.0, env * 4.0, env);
            wave *= float3(normalOS.xy, uv0.w);
            return positionOS + wave * float3(uv0.w, uv0.w, 0.0);
        }

        // rgb = colour, a = final alpha (before near-plane / soft-particle / mode).
        half4 VO02_Shade(float4 uv0, half4 vertexColor)
        {
            float time = VO02_FxTime();
            half dissolveCustom = (half)uv0.z;

            float2 mainUV = uv0.xy * _MainTex_ST.xy + _MainTex_ST.zw
                          + time * float2(_Main_X_Speed, _Main_Y_Speed);
            half4 mainTex = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV);
            half mainAlpha = lerp(mainTex.a, mainTex.g, _Use_G_Channel_Alpha);

            float2 noiseUV = uv0.xy * _NoiseTex_ST.xy + _NoiseTex_ST.zw;
            noiseUV.y = noiseUV.x * _Twist + noiseUV.y;
            noiseUV += time * float2(_Noise_X_Speed, _Noise_Y_Speed);
            half noise = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, noiseUV).g;

            half dissolved = mainAlpha * noise - dissolveCustom;
            half gradeSrc = lerp(dissolved, (half)uv0.x, _ColorGradation);
            half grade = saturate((gradeSrc + _Color_Offset) * _Color_Range);
            half4 tint = lerp(_SubColor, _MainColor, grade);

            half4 texColor = lerp(mainTex * vertexColor, vertexColor - mainTex * vertexColor, _Use_G_Channel_Alpha);
            half4 color = texColor * tint * _Intensity_Color;
            half lerpT = saturate((gradeSrc + _LerpColor_Offset) * _LerpColor_Range);
            color = lerp(color, _LerpColor * _LerpColor_Intensity, lerpT);

            #ifdef _MASKTEX
            float2 maskUV = uv0.xy * _MaskTex_ST.xy + _MaskTex_ST.zw;
            half mask = SAMPLE_TEXTURE2D(_MaskTex, sampler_MaskTex, maskUV).g;
            #else
            half mask = 1.0h;
            #endif

            half alpha = dissolved / (1.0h - dissolveCustom) * _Intensity_Alpha * color.a * vertexColor.a;
            alpha = saturate(mask * alpha) * saturate(_EffectAlpha);
            return half4(color.rgb, alpha);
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
            #pragma shader_feature_local_fragment _MASKTEX

            #define MMN_FX_USE_DEPTH

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "../Include/MMN_FX_Common.hlsl"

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
                float4 screenPos : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                float3 positionOS = VO02_WaveOffset(v.positionOS.xyz, v.normalOS, v.uv0, v.uv1);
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
                half4 shaded = VO02_Shade(i.uv0, i.color);
                half3 color = shaded.rgb;
                half alpha = shaded.a;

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
            #pragma shader_feature_local_fragment _RAYCAST_ON
            #pragma shader_feature_local_fragment _MASKTEX

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
            #include "../Include/MMN_FX_Common.hlsl"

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
                float4 screenPos : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                float3 positionWS = TransformObjectToWorld(VO02_WaveOffset(v.positionOS.xyz, v.normalOS, v.uv0, v.uv1));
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
                o.screenPos = ComputeScreenPos(o.positionCS);
                o.uv0 = v.uv0;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                half3 color = 0;
                half alpha = VO02_Shade(i.uv0, i.color).a;
                alpha *= MMN_NearPlaneFade(i.positionWS, i.screenPos, _NearPlaneAlpha,
                                           _NearPlaneAlphaEdge, _NearPlaneInvertDistance,
                                           _NearPlaneDirectionMode, _NearPlaneDirectionValue,
                                           _RaycastMinimumAlpha, _NearPlaneDitherMode);
                #if defined(_RAYCAST_ON)
                alpha *= saturate(max(1.0h - _RaycastHarftoneClip, _RaycastMinimumAlpha));
                #endif
                MMN_ApplyModeTransition(color, alpha, _Mode, _TransitionValue, _SpawnTransition);
                clip(alpha - 0.05h);
                return 0;
            }
            ENDHLSL
        }
    }
    FallBack Off
}
