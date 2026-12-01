// Recreation of the shipped MMN/FX/Amplify shader/FX_NormalDistortion.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_NormalDistortion.contract.json).
// The maths is transcribed from the shipped D3D11 bytecode
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_NormalDistortion.asm.txt, dumped from
// AssetPackages/Starter/0011.blob chunk 80 after the November repack).
// The LOD 300 pass is tagged LightMode "Distortion" and draws only through the "MMN Distortion"
// RenderObjects feature on URP-HighFidelity-Renderer. It resamples _CameraOpaqueTexture at the
// screen position pushed by the noise; with _NormalTexture off the push direction is the
// undivided screen position scaled by MainTex.g, which is what the shipped program does.
// The LOD 100 fallback writes transparent black, so low quality drops the effect.
//
// NOT-IMPLEMENTED: the FOG_LINEAR variant (client fog globals divide by zero when unset).
// NOT-IMPLEMENTED: the DEBUG_DISPLAY variant (URP rendering debugger only).
// NOT-IMPLEMENTED: _AlphaCutoff and _EmissionColor. Both are in the property block but no
//                  shipped variant reads them.
Shader "MMN/FX/Amplify shader/FX_NormalDistortion"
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
        [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "black" {}
        [ToggleUI] _NormalTexture ("NormalTexture", Float) = 0
        _Distortion_Power ("Distortion_Power", Float) = 1
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        [Enum(UnityEngine.Rendering.BlendMode)] [Header(Rendering Options)] [Space()] _BlendSrc ("Blend Src", Float) = 5
        _Noise_X_Speed ("Noise_X_Speed", Float) = 0
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendSrcA ("Blend Src Alpha", Float) = 1
        _Noise_Y_Speed ("Noise_Y_Speed", Float) = 0
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        [Space()] _Twist ("Twist", Float) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        _texcoord ("_texcoord", 2D) = "white" {}
    }

    HLSLINCLUDE
    #pragma target 4.5
    #define MMN_FX_USE_DEPTH
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareOpaqueTexture.hlsl"
    #include "../Include/MMN_FX_Common.hlsl"

    TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
    TEXTURE2D(_NoiseTex); SAMPLER(sampler_NoiseTex);
    TEXTURE2D(_texcoord); SAMPLER(sampler_texcoord);

    CBUFFER_START(UnityPerMaterial)
        float4 _MainTex_ST;
        float4 _NoiseTex_ST;
        float4 _texcoord_ST;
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
        float _NormalTexture;
        float _Distortion_Power;
        float _BlendSrc;
        float _Noise_X_Speed;
        float _BlendDst;
        float _BlendSrcA;
        float _Noise_Y_Speed;
        float _CullMode;
        float _Twist;
        float _ZTest;
    CBUFFER_END

    struct Attributes { float4 positionOS : POSITION; float2 uv : TEXCOORD0; float4 color : COLOR; };
    struct Varyings { float4 positionCS : SV_POSITION; float2 uv : TEXCOORD0; float4 screenPos : TEXCOORD1; float3 positionWS : TEXCOORD2; float4 color : COLOR; };

    Varyings vert(Attributes v)
    {
        Varyings o = (Varyings)0;
        VertexPositionInputs p = GetVertexPositionInputs(v.positionOS.xyz);
        o.positionCS = p.positionCS;
        o.positionWS = p.positionWS;
        o.screenPos = p.positionNDC;
        o.uv = v.uv;
        o.color = v.color;
        return o;
    }
    ENDHLSL

    SubShader
    {
        LOD 300
        Tags
        {
            "Queue" = "Transparent"
            "RenderType" = "Transparent"
            "RenderPipeline" = "UniversalPipeline"
        }

        Pass
        {
            Name "Unlit"
            Tags { "LightMode" = "Distortion" }
            Blend [_BlendSrc] [_BlendDst], [_BlendSrcA] [_BlendDst]
            BlendOp Add
            ZWrite Off
            ZTest [_ZTest]
            Cull [_CullMode]

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma shader_feature_local_fragment _RAYCAST_ON

            half4 frag(Varyings i) : SV_Target
            {
                half3 main = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv * _MainTex_ST.xy + _MainTex_ST.zw).rga;
                float2 screenPush = main.g * i.screenPos.xy;
                float2 normalPush = float2(main.r * main.b, main.g) * 2.0 - 1.0;
                float2 push = lerp(screenPush, normalPush, _NormalTexture);

                float2 noiseUV = i.uv * _NoiseTex_ST.xy + _NoiseTex_ST.zw;
                noiseUV.y += noiseUV.x * _Twist;
                noiseUV += MMN_FxTime() * float2(_Noise_X_Speed, _Noise_Y_Speed);
                half noise = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, noiseUV).g;

                push *= noise * i.color.a * _Distortion_Power * -0.05;
                half3 color = SampleSceneColor((i.screenPos.xy + push) / i.screenPos.w);

                half alpha = MMN_NearPlaneFade(i.positionWS, i.screenPos, _NearPlaneAlpha,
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

    SubShader
    {
        LOD 100
        Tags
        {
            "Queue" = "Transparent"
            "RenderType" = "Transparent"
            "RenderPipeline" = "UniversalPipeline"
        }

        Pass
        {
            Name "Unlit"
            Blend [_BlendSrc] [_BlendDst], [_BlendSrcA] [_BlendDst]
            BlendOp Add
            ZWrite Off
            ZTest [_ZTest]
            Cull [_CullMode]

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            half4 frag(Varyings i) : SV_Target
            {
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
