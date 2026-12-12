// Recreation of the shipped MMN/FX/Amplify shader/FX_Dissolve_Div_Mesh_Billbored.
//
// Properties follow the extracted contract
// (Contracts/Original/MMN_FX_Amplify_shader_FX_Dissolve_Div_Mesh_Billbored.contract.json).
// Tags, render states and maths are read from the shader in
// AssetPackages/Starter/0011.blob chunk 69; its D3D11 bytecode is dumped into
// _re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Dissolve_Div_Mesh_Billbored.asm.txt.
//
// Vertex: the mesh (offset by _Pivot) is rebuilt on the camera axes, scaled by the object's
// axis lengths and placed at the object origin. _BillboredType 0 keeps the mesh,
// 1 faces the camera, 2 keeps world up as the vertical axis.
// Fragment: Amplify Flipbook off raw _TimeParameters.x * _Speed, rows counted from the top.
// NoiseTex G - 0.5 distorts the flipbook UV; its UV is offset by world-space XY.
// The dissolve threshold is _DefaultValues (no Custom1 stream); alpha is divided by
// (1 - _DefaultValues). Colour gradation reads the dissolved alpha, or the raw mesh V when
// _ColorGradation = UV.
// MainTex / NoiseTex are sampled without _GlobalMipBias, hence PLATFORM_SAMPLE_TEXTURE2D.
//
// The shipped pass blends alpha with [_BlendSrcA] [_BlendDst]; _BlendSrcA is not in the
// contract, so alpha uses [_BlendSrc] like the other recreated Amplify shaders.
//
// NOT-IMPLEMENTED: FOG_LINEAR (_FogReceive has no effect). DEBUG_DISPLAY.
Shader "MMN/FX/Amplify shader/FX_Dissolve_Div_Mesh_Billbored"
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
        [Toggle] _Use_G_Channel_Alpha ("Use_G_Channel_Alpha", Float) = 0
        [Header(Flipbook)] [Space()] _Colums ("Colums", Float) = 1
        _Rows ("Rows", Float) = 1
        _Speed ("Speed", Float) = 1
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        _Noise_X_Speed ("Noise_X_Speed", Float) = 1
        _Noise_Y_Speed ("Noise_Y_Speed", Float) = 1
        [Header(Distortion)] [Space()] _Distortion_X_Power ("Distortion_X_Power", Float) = 1
        _Distortion_Y_Power ("Distortion_Y_Power", Float) = 1
        [Enum(Default,0,Billbored,1,Stretched,2)] [Header(Type)] [Space()] _BillboredType ("BillboredType", Float) = 1
        _Pivot ("Pivot", Vector) = (0,0,0,0)
        [Enum(Alpha,0,UV,1)] [Header(Color)] [Space()] _ColorGradation ("Color Gradation", Float) = 0
        _MainColor ("Main Color", Color) = (0.501961,0.501961,0.501961,1)
        _SubColor ("Sub Color", Color) = (1,1,1,1)
        [Space(5)] _Color_Offset ("Color_Offset", Float) = 0
        _Color_Range ("Color_Range", Float) = 1
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        [Enum(UnityEngine.Rendering.BlendMode)] [Header(Rendering Options)] [Space()] _BlendSrc ("Blend Src", Float) = 5
        _DefaultValues ("Default Values", Float) = 0
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        _Intensity_Alpha ("Intensity_Alpha", Float) = 1
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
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

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                float4 _NoiseTex_ST;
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
                float _Colums;
                float _Rows;
                float _Speed;
                float _Noise_X_Speed;
                float _Noise_Y_Speed;
                float _Distortion_X_Power;
                float _Distortion_Y_Power;
                float _BillboredType;
                float4 _Pivot;
                float _ColorGradation;
                float4 _MainColor;
                float4 _SubColor;
                float _Color_Offset;
                float _Color_Range;
                float _ZTest;
                float _BlendSrc;
                float _DefaultValues;
                float _Intensity_Color;
                float _Intensity_Alpha;
                float _BlendDst;
                float _CullMode;
                float _EffectAlpha;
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

            Varyings vert(Attributes v)
            {
                float3 viewRight = normalize(UNITY_MATRIX_V[0].xyz);
                float3 viewUp = normalize(UNITY_MATRIX_V[1].xyz);
                float3 viewForward = normalize(UNITY_MATRIX_V[2].xyz);
                float3 up = lerp(viewUp, float3(0.0, 1.0, 0.0), saturate(_BillboredType - 1.0));

                float3 pivoted = v.positionOS.xyz + _Pivot.xyz;
                float3 axisScale = float3(length(UNITY_MATRIX_M._m00_m10_m20),
                                          length(UNITY_MATRIX_M._m01_m11_m21),
                                          length(UNITY_MATRIX_M._m02_m12_m22));
                float3 billboardWS = viewRight * (axisScale.x * pivoted.x)
                                   + up * (axisScale.y * pivoted.y)
                                   - viewForward * (axisScale.z * pivoted.z)
                                   + UNITY_MATRIX_M._m03_m13_m23;
                float3 positionOS = lerp(pivoted, TransformWorldToObject(billboardWS),
                                         saturate(_BillboredType));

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
                float total = min(_Colums * _Rows + 1.0, _Colums * _Rows);
                float index = floor(fmod(_TimeParameters.x * _Speed / total, 1.0) * total);
                index += index < 0.0 ? total : 0.0;
                float column = round(fmod(index / _Colums, 1.0) * _Colums);
                float row = round(fmod((index - column) / _Colums / _Rows, 1.0) * _Rows);
                float2 tile = 1.0 / float2(_Colums, _Rows);
                float2 mainUV = (i.uv0.xy * _MainTex_ST.xy + _MainTex_ST.zw) * tile
                              + tile * float2(column, trunc(_Rows - 1.0) - row);

                float2 noiseUV = i.uv0.xy * _NoiseTex_ST.xy + _NoiseTex_ST.zw + i.positionWS.xy
                               + MMN_FxTime() * float2(_Noise_X_Speed, _Noise_Y_Speed);
                half noise = PLATFORM_SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, noiseUV).g - 0.5h;
                mainUV += noise * float2(_Distortion_X_Power, _Distortion_Y_Power);

                half4 mainTex = PLATFORM_SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV);
                half mask = lerp(mainTex.a, mainTex.g, _Use_G_Channel_Alpha) - _DefaultValues;
                half gradeSrc = lerp(mask, (half)i.uv0.y, _ColorGradation);
                half grade = saturate((gradeSrc + _Color_Offset) * _Color_Range);
                half4 tint = lerp(_SubColor, _MainColor, grade);

                half3 color = lerp(mainTex.rgb * tint.rgb, tint.rgb, _Use_G_Channel_Alpha)
                            * _Intensity_Color * i.color.rgb;
                half alpha = saturate(mask / (1.0h - _DefaultValues) * _Intensity_Alpha)
                           * tint.a * i.color.a * saturate(_EffectAlpha);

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
