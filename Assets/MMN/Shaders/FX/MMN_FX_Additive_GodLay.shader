// Recreation of the shipped MMN/FX/Amplify shader/Environment/Additive_GodLay.
//
// Properties and render states follow the extracted contract
// (Contracts/Original/MMN_FX_Amplify_shader_Environment_Additive_GodLay.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/Starter/0011.blob chunk 54 into
// _re_work/shader_contracts/MMN_FX_Amplify_shader_Environment_Additive_GodLay.asm.txt.
//
// _GodlayTex is sampled three times with the raw mesh UV (no _ST): R scrolled along U at
// speed*1000, G unscrolled, B scrolled along U at speed*100; the three are multiplied.
// The original samples it without _GlobalMipBias, hence PLATFORM_SAMPLE_TEXTURE2D.
// Tint is _Color*_Intensive faded up over object-space height _Float0, blended to
// _Color_Night*_Intensive_Night (height _Float1) by (1 - _Global_Night2Day) * _NightToggle.
// |N.V|^_Softness (capped at 1) fades the cone where it turns edge-on.
// Alpha starts at 1; only the shared near-plane / raycast / soft-particle block changes it.
//
// _Global_Night2Day is a client global. Unset it is 0, which reads as night.
//
// NOT-IMPLEMENTED: FOG_LINEAR (_FogReceive has no effect). DEBUG_DISPLAY.
Shader "MMN/FX/Amplify shader/Environment/Additive_GodLay"
{
                    Properties
    {
        _EmissionColor ("Emission Color", Color) = (1,1,1,1)
        _AlphaCutoff ("Alpha Cutoff ", Range(0, 1)) = 0.5
        _GodlayTex ("Godlay Texture", 2D) = "white" {}
        _Softness ("Softness", Range(0, 10)) = 1
        _Speed ("Speed", Range(0, 3)) = 0.3
        _Color ("Color", Color) = (1,1,1,1)
        _Intensive ("Intensive", Range(0, 1)) = 0.3
        _Float0 ("柔和高度调节", Range(1, 10)) = 2
        [Toggle] [Space()] [Header(Night Setting)] [Space()] _NightToggle ("应用夜间设置", Float) = 0
        _Color_Night ("Color_Night", Color) = (1,1,1,1)
        _Intensive_Night ("Intensive_Night", Range(0, 1)) = 0.3
        _Float1 ("柔和高度调节（夜）", Range(1, 10)) = 2
        [Enum(UnityEngine.Rendering.BlendMode)] [Header(Rendering Options)] [Space()] _BlendSrc ("Blend Src", Float) = 5
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
        [Enum(UnityEngine.Rendering.CullMode)] [Header(Z Buffer)] [Space(10)] _CullMode ("Cull Mode", Float) = 0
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
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 0
    }

    SubShader
    {
        Tags
        {
            "Queue" = "Transparent+100"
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

            TEXTURE2D(_GodlayTex); SAMPLER(sampler_GodlayTex);

            float _Global_Night2Day;

            CBUFFER_START(UnityPerMaterial)
                float4 _NearPlaneAlphaEdge;
                float4 _NearPlaneDirectionValue;
                half4 _EmissionColor;
                half4 _Color;
                half4 _Color_Night;
                half _AlphaCutoff;
                half _Softness;
                float _Speed;
                half _Intensive;
                float _Float0;
                half _NightToggle;
                half _Intensive_Night;
                float _Float1;
                half _BlendSrc;
                half _BlendDst;
                half _CullMode;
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
                half _ZTest;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float4 uv0 : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float4 screenPos : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float positionOSY : TEXCOORD3;
                float3 normalWS : TEXCOORD4;
            };

            Varyings vert(Attributes v)
            {
                Varyings o;
                VertexPositionInputs positions = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = positions.positionCS;
                o.positionWS = positions.positionWS;
                o.screenPos = positions.positionNDC;
                o.uv = v.uv0.xy;
                o.positionOSY = v.positionOS.y;
                o.normalWS = TransformObjectToWorldNormal(v.normalOS);
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float scroll = frac(_TimeParameters.x * 0.001) * _Speed;
                float2 scrolledU = scroll * float2(1000.0, 100.0) + i.uv.x;

                float3 viewDir = normalize(_WorldSpaceCameraPos - i.positionWS);
                half ndv = (half)dot(i.normalWS, viewDir);

                half2 height = (half2)saturate(i.positionOSY / float2(_Float0, _Float1));
                half3 day = _Color.rgb * _Intensive * height.x;
                half3 night = height.y * _Color_Night.rgb * _Intensive_Night;
                half nightAmount = (1.0h - saturate((half)_Global_Night2Day)) * _NightToggle;
                half3 tint = lerp(day, night, nightAmount);

                half rays = PLATFORM_SAMPLE_TEXTURE2D(_GodlayTex, sampler_GodlayTex, float2(scrolledU.x, i.uv.y)).r;
                rays *= PLATFORM_SAMPLE_TEXTURE2D(_GodlayTex, sampler_GodlayTex, i.uv).g;
                rays *= PLATFORM_SAMPLE_TEXTURE2D(_GodlayTex, sampler_GodlayTex, float2(scrolledU.y, i.uv.y)).b;
                rays *= min(pow(abs(ndv), _Softness), 1.0h);

                half3 color = tint * rays;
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
    FallBack Off
}
