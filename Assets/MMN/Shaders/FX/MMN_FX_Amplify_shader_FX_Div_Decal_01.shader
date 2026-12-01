// Recreation of the shipped MMN/FX/Amplify shader/FX_Div_Decal_01.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Div_Decal_01.contract.json).
// The maths is transcribed from the shipped D3D11 bytecode
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Div_Decal_01.asm.txt, dumped from
// AssetPackages/0263.blob chunk 53 after the November repack).
// A projected box decal: the scene position is rebuilt from depth, moved into the unit cube's
// object space and textured on its XY face. The pass is tagged LightMode "Decal" and draws only
// through the "MMN Decal" RenderObjects feature on URP-HighFidelity-Renderer.
// _DimmingFactor / _IsControlPlayer are client globals, zero outside the game.
//
// NOT-IMPLEMENTED: the FOG_LINEAR variant (client fog globals divide by zero when unset).
// NOT-IMPLEMENTED: the DEBUG_DISPLAY variant (URP rendering debugger only).
// NOT-IMPLEMENTED: _AlphaCutoff and _EmissionColor. Both are in the property block but no
//                  shipped variant reads them; _Cutout is the threshold actually used.
Shader "MMN/FX/Amplify shader/FX_Div_Decal_01"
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
        [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        [ToggleUI] _Use_G_Channel_Alpha ("Use_G_Channel_Alpha", Float) = 0
        [ToggleUI] [Enum(Noraml,0,Polar,1)] _Type ("Type", Float) = 0
        _ParallaxScale ("Parallax Scale", Range(-0.5, 0)) = 0
        [Space()] _Main_Tile_U ("Main_Tile_U", Float) = 1
        _Main_Tile_V ("Main_Tile_V", Float) = 1
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        _Noise_X_Speed ("Noise_X_Speed", Float) = 1
        _Noise_Y_Speed ("Noise_Y_Speed", Float) = 1
        [Space()] _Noise_Tile_U ("Noise_Tile_U", Float) = 1
        _Noise_Tile_V ("Noise_Tile_V", Float) = 1
        [Space(10)] _Distortion_Offset ("Distortion_Offset", Float) = 0
        [Header(Distortion)] [Space()] _Distortion_X_Power ("Distortion_X_Power", Float) = 1
        _Distortion_Y_Power ("Distortion_Y_Power", Float) = 1
        [Header(AddNoise Texture)] [Space()] _AddNoiseTex ("AddNoiseTex", 2D) = "white" {}
        _AddNoise_X_Speed ("AddNoise_X_Speed", Float) = 1
        _AddNoise_Y_Speed ("AddNoise_Y_Speed", Float) = 1
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        [Space()] _AddNoise_Tile_U ("AddNoise_Tile_U", Float) = 1
        _AddNoise_Tile_V ("AddNoise_Tile_V", Float) = 1
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        [Enum(Alpha,0,UV,1)] [Header(Color)] [Space()] _ColorGradation ("Color Gradation", Float) = 0
        _MainColor ("Main Color", Color) = (0.501961,0.501961,0.501961,1)
        _SubColor ("Sub Color", Color) = (1,1,1,1)
        _BaseColor ("베이스 틴트", Color) = (1,1,1,1)
        [Space(5)] _Color_Offset ("Color_Offset", Float) = 0
        _Color_Range ("Color_Range", Float) = 1
        _EffectAlpha ("EffectAlpha", Float) = 1
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        _Intensity_Alpha ("Intensity_Alpha", Float) = 1
        _Cutout ("Cutout", Float) = 0
        [Enum(UnityEngine.Rendering.BlendMode)] [Header(Rendering Options)] [Space()] _BlendSrc ("Blend Src", Float) = 5
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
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
            Tags { "LightMode" = "Decal" }
            Blend [_BlendSrc] [_BlendDst]
            BlendOp Add
            ZWrite Off
            ZTest Always
            Cull Front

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

            float _DimmingFactor;
            float _IsControlPlayer;

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                float4 _NoiseTex_ST;
                float4 _AddNoiseTex_ST;
                float4 _EmissionColor;
                float _AlphaCutoff;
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
                float _Type;
                float _ParallaxScale;
                float _Main_Tile_U;
                float _Main_Tile_V;
                float _Noise_X_Speed;
                float _Noise_Y_Speed;
                float _Noise_Tile_U;
                float _Noise_Tile_V;
                float _Distortion_Offset;
                float _Distortion_X_Power;
                float _Distortion_Y_Power;
                float _AddNoise_X_Speed;
                float _AddNoise_Y_Speed;
                float _ZTest;
                float _AddNoise_Tile_U;
                float _AddNoise_Tile_V;
                float _CullMode;
                float _ColorGradation;
                float4 _MainColor;
                float4 _SubColor;
                float4 _BaseColor;
                float _Color_Offset;
                float _Color_Range;
                float _EffectAlpha;
                float _Intensity_Color;
                float _Intensity_Alpha;
                float _Cutout;
                float _BlendSrc;
                float _BlendDst;
            CBUFFER_END

            struct Attributes { float4 positionOS : POSITION; float4 uv0 : TEXCOORD0; };
            struct Varyings { float4 positionCS : SV_POSITION; float4 uv0 : TEXCOORD0; float4 screenPos : TEXCOORD1; float3 positionWS : TEXCOORD2; };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                VertexPositionInputs p = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = p.positionCS;
                o.positionWS = p.positionWS;
                o.screenPos = p.positionNDC;
                o.uv0 = v.uv0;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float2 screenUV = i.screenPos.xy / i.screenPos.w;
                float3 sceneWS = ComputeWorldSpacePosition(screenUV, SampleSceneDepth(screenUV), UNITY_MATRIX_I_VP);
                float3 box = TransformWorldToObject(sceneWS);
                half boxMask = all(box >= -0.5) && all(box < 0.5) ? 1.0h : 0.0h;

                float2 boxUV = box.xy + 0.5;
                float2 polar = float2(length(box.xy) * 2.0, atan2(box.x, box.y) * 0.159155);
                float t = MMN_FxTime();

                // Polar scrolls run off raw _Time.y while the cartesian ones use the 1000 s saw.
                float2 noiseTile = float2(_Noise_Tile_U, _Noise_Tile_V);
                float2 noiseSpeed = float2(_Noise_X_Speed, _Noise_Y_Speed);
                float2 noiseUV = lerp(boxUV * noiseTile + t * noiseSpeed,
                                      polar * noiseTile + _Time.y * noiseSpeed, _Type);
                half noise = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, noiseUV).g + _Distortion_Offset;

                float2 mainUV = lerp(boxUV * float2(_Main_Tile_U, _Main_Tile_V), polar, _Type);
                mainUV += noise * float2(_Distortion_X_Power, _Distortion_Y_Power);
                half4 main = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV);

                float2 addTile = float2(_AddNoise_Tile_U, _AddNoise_Tile_V);
                float2 addSpeed = float2(_AddNoise_X_Speed, _AddNoise_Y_Speed);
                float2 addUV = lerp(boxUV * addTile + t * addSpeed,
                                    polar * addTile + _Time.y * addSpeed, _Type);
                half addNoise = SAMPLE_TEXTURE2D(_AddNoiseTex, sampler_AddNoiseTex, addUV).g;
                half height = addNoise * lerp(main.a, main.g, _Use_G_Channel_Alpha);

                float3 viewOS = normalize(TransformWorldToObjectDir(_WorldSpaceCameraPos - i.positionWS));
                half4 shifted = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV + viewOS.xy * height * _ParallaxScale);
                half shiftedAlpha = lerp(shifted.a, shifted.g, _Use_G_Channel_Alpha);

                half gradSource = lerp((half)i.uv0.x, (half)polar.x, _Type);
                half gradation = saturate((lerp(shiftedAlpha, gradSource, _ColorGradation) + _Color_Offset) * _Color_Range);
                half4 tint = lerp(_SubColor, _MainColor, gradation);

                half3 color = lerp(main.rgb * tint.rgb, tint.rgb, _Use_G_Channel_Alpha)
                            * _BaseColor.rgb * _Intensity_Color * shifted.rgb;
                color *= 1.0h + _DimmingFactor * _IsControlPlayer;

                half cutout = saturate(_Cutout);
                half alpha = saturate((height - cutout) / (1.0001h - cutout) * _Intensity_Alpha)
                           * tint.a * _BaseColor.a * boxMask * saturate(_EffectAlpha);

                alpha *= MMN_NearPlaneFade(sceneWS, i.screenPos, _NearPlaneAlpha,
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
