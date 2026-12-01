// Recreation of the shipped MMN/FX/Amplify shader/FX_Default_VertexOffset.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Default_VertexOffset.contract.json).
// The maths is transcribed from the shipped D3D11 bytecode
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Default_VertexOffset.asm.txt, dumped from
// AssetPackages/Starter/0011.blob chunk 61 after the November repack).
// _Use_VretexColor switches the vertex offset from a normal pulse to a flutter driven by
// vertex colour B, and stops vertex colour RGB from tinting the texture. The shipped program
// maps the world-space flutter back with the full WorldToObject matrix, translation included;
// that is kept as-is.
//
// NOT-IMPLEMENTED: the FOG_LINEAR variant (client fog globals divide by zero when unset).
// NOT-IMPLEMENTED: the DEBUG_DISPLAY variant (URP rendering debugger only).
// NOT-IMPLEMENTED: _AlphaCutoff and _EmissionColor. Both are in the property block but no
//                  shipped variant reads them; the pass blends and never clips.
Shader "MMN/FX/Amplify shader/FX_Default_VertexOffset"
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
        [Header(Custom1.x     p_Speed)] [Header(Custom1.y     p_Size.x)] [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        [ToggleUI] _Use_G_Channel_Alpha ("Use_G_Channel_Alpha", Float) = 0
        [Header(Mask Texture)] [Space()] _MaskTex ("MaskTex", 2D) = "white" {}
        [ToggleUI] [Header(Vertex Option)] [Space()] _Use_VretexColor ("Use_VretexColor", Float) = 0
        _VelocityVector ("Velocity Vector", Vector) = (0,1,0,0)
        _VertexOffset_Speed ("VertexOffset_Speed", Float) = 1
        _Sphereofinfluence ("Sphere of influence", Range(0, 0.9)) = 0.9
        _VertexOffset_Power ("VertexOffset_Power", Float) = 1
        _SinScope ("Sin Scope", Float) = 20
        _Threshold ("Threshold", Float) = 10
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        _Intensity_Alpha ("Intensity_Alpha", Float) = 1
        _Color ("Color", Color) = (1,1,1,1)
        [Enum(Default,0,Only Day,1,Only Night,2)] [Space()] _Day_Alpha ("Day_Alpha", Float) = 0
        [Enum(UnityEngine.Rendering.BlendMode)] [Header(Rendering Options)] [Space()] _BlendSrc ("Blend Src", Float) = 5
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        _EffectAlpha ("EffectAlpha", Float) = 1
        _texcoord ("_texcoord", 2D) = "white" {}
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
            TEXTURE2D(_MaskTex); SAMPLER(sampler_MaskTex);
            TEXTURE2D(_texcoord); SAMPLER(sampler_texcoord);

            // Client time-of-day blend, 0 at night and 1 at noon. Unset outside the game, which
            // only matters for materials that set _Day_Alpha to Only Day / Only Night.
            float _Global_Night2Day;

            CBUFFER_START(UnityPerMaterial)
                float4 _MainTex_ST;
                float4 _MaskTex_ST;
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
                float _Use_G_Channel_Alpha;
                float _Use_VretexColor;
                float4 _VelocityVector;
                float _VertexOffset_Speed;
                float _Sphereofinfluence;
                float _VertexOffset_Power;
                float _SinScope;
                float _Threshold;
                float _Intensity_Color;
                float _Intensity_Alpha;
                float4 _Color;
                float _Day_Alpha;
                float _BlendSrc;
                float _BlendDst;
                float _CullMode;
                float _ZTest;
                float _EffectAlpha;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float4 uv0 : TEXCOORD0;
                float4 uv1 : TEXCOORD1;
                float4 uv2 : TEXCOORD2;
                float4 color : COLOR;
            };
            struct Varyings { float4 positionCS : SV_POSITION; float4 uv0 : TEXCOORD0; float4 screenPos : TEXCOORD1; float3 positionWS : TEXCOORD2; float4 color : COLOR; };

            Varyings vert(Attributes v)
            {
                float time = MMN_FxTime();

                // Flutter: swing across the particle's travel direction (TEXCOORD1) and
                // _VelocityVector. Vertex colour B is the per-vertex phase and damping.
                float3 swingDir = normalize(cross(v.uv1.xyz, _VelocityVector.xyz));
                float swing = sin((v.color.b * 2.0 - 1.0) * _SinScope * 0.1 + time * v.uv2.w) * _Threshold;
                float3 flutterWS = swingDir * swing * lerp(1.0, _Sphereofinfluence, v.color.b);
                float3 flutterOS = mul(unity_WorldToObject, float4(flutterWS, 1.0)).xyz;

                // Pulse: push along the normal, masked by _MaskTex.g and scaled by Custom1.w.
                float mask = SAMPLE_TEXTURE2D_LOD(_MaskTex, sampler_MaskTex, v.uv0.xy * _MaskTex_ST.xy + _MaskTex_ST.zw, 0).g;
                float pulse = sin(v.uv0.z * 10.0 + time * _VertexOffset_Speed) * mask * _VertexOffset_Power;
                float3 pulseOS = pulse * v.normalOS * v.uv0.w;

                float3 positionOS = v.positionOS.xyz + lerp(pulseOS, flutterOS, _Use_VretexColor);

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
                half4 tex = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv0.xy * _MainTex_ST.xy + _MainTex_ST.zw);
                half3 tinted = lerp(tex.rgb * i.color.rgb, i.color.rgb, _Use_G_Channel_Alpha);
                half3 color = lerp(tinted, tex.rgb, _Use_VretexColor) * _Intensity_Color * _Color.rgb;
                half texAlpha = lerp(tex.a, tex.g, _Use_G_Channel_Alpha);

                // _Day_Alpha: 0 always on, 1 only during the day, 2 only at night.
                half daylight = saturate(_Global_Night2Day);
                half timeOfDay = lerp(1.0h, daylight, saturate(_Day_Alpha));
                timeOfDay += saturate(_Day_Alpha - 1.0h) * (1.0h - 2.0h * timeOfDay);

                half alpha = saturate(timeOfDay * texAlpha * _Intensity_Alpha * i.color.a) * saturate(_EffectAlpha);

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
