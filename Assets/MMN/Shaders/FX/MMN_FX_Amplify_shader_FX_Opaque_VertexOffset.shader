// Recreation of the shipped MMN/FX/Amplify shader/FX_Opaque_VertexOffset.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Opaque_VertexOffset.contract.json).
// The maths is transcribed from the shipped D3D11 bytecode
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Opaque_VertexOffset.asm.txt, dumped from
// AssetPackages/0263.blob chunk 57 after the November repack).
// The opaque sibling of FX_Default_VertexOffset's flutter mode: colour is
// MainTex.rgb * _Color.rgb * _Intensity_Color and vertex colour only drives the motion.
// _EffectAlpha fades the mesh with a 4x4 screen-door clip taken at the unmoved position.
//
// NOT-IMPLEMENTED: the FOG_LINEAR variant (client fog globals divide by zero when unset).
// NOT-IMPLEMENTED: the DEBUG_DISPLAY variant (URP rendering debugger only).
// NOT-IMPLEMENTED: _AlphaCutoff and _EmissionColor. Both are in the property block but no
//                  shipped variant reads them.
Shader "MMN/FX/Amplify shader/FX_Opaque_VertexOffset"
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
        [Header(Custom1.x    Sin Speed)] [Header(Main Texture)] [Space()] _MainTex ("MainTex", 2D) = "white" {}
        [Header(Vertex Option)] [Space()] _VelocityVector ("Velocity Vector", Vector) = (0,1,0,0)
        _Sphereofinfluence ("Sphere of influence", Range(0, 0.9)) = 0.9
        _SinScope ("Sin Scope", Float) = 20
        _Threshold ("Threshold", Float) = 10
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
        _EffectAlpha ("EffectAlpha", Float) = 1
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        _Color ("Color", Color) = (1,1,1,1)
        _texcoord ("_texcoord", 2D) = "white" {}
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
        #pragma target 4.5
        #define MMN_FX_USE_DEPTH
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
        #include "../Include/MMN_FX_Common.hlsl"

        TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
        TEXTURE2D(_texcoord); SAMPLER(sampler_texcoord);

        CBUFFER_START(UnityPerMaterial)
            float4 _MainTex_ST;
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
            float4 _VelocityVector;
            float _Sphereofinfluence;
            float _SinScope;
            float _Threshold;
            float _CullMode;
            float _ZTest;
            float _EffectAlpha;
            float _Intensity_Color;
            float4 _Color;
        CBUFFER_END

        // Swings the vertex across the particle's travel direction (TEXCOORD1) and _VelocityVector.
        // Vertex colour B is the per-vertex phase and damping, TEXCOORD2.w the frequency. The
        // world-space swing goes back through the full WorldToObject matrix, translation included,
        // as the shipped program does.
        float3 FlutterPosition(float3 positionOS, float3 travel, float frequency, float phase)
        {
            float swing = sin((phase * 2.0 - 1.0) * _SinScope * 0.1 + MMN_FxTime() * frequency) * _Threshold;
            float3 flutterWS = normalize(cross(travel, _VelocityVector.xyz)) * swing * lerp(1.0, _Sphereofinfluence, phase);
            return positionOS + mul(unity_WorldToObject, float4(flutterWS, 1.0)).xyz;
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
            #pragma vertex vert
            #pragma fragment frag
            #pragma shader_feature_local_fragment _RAYCAST_ON

            static const float kScreenDoor4x4[16] =
            {
                1, 9, 3, 11,
                13, 5, 15, 7,
                4, 12, 2, 10,
                16, 8, 14, 6
            };

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv0 : TEXCOORD0;
                float4 uv1 : TEXCOORD1;
                float4 uv2 : TEXCOORD2;
                float4 color : COLOR;
            };
            struct Varyings { float4 positionCS : SV_POSITION; float2 uv : TEXCOORD0; float4 screenPos : TEXCOORD1; float4 restScreenPos : TEXCOORD2; float3 positionWS : TEXCOORD3; };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                VertexPositionInputs p = GetVertexPositionInputs(FlutterPosition(v.positionOS.xyz, v.uv1.xyz, v.uv2.w, v.color.b));
                o.positionCS = p.positionCS;
                o.positionWS = p.positionWS;
                o.screenPos = p.positionNDC;
                o.restScreenPos = GetVertexPositionInputs(v.positionOS.xyz).positionNDC;
                o.uv = v.uv0;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float2 pixel = i.restScreenPos.xy / i.restScreenPos.w * _ScaledScreenParams.xy;
                if (_ProjectionParams.x < 0.0)
                    pixel.y = _ScaledScreenParams.y - pixel.y;
                int2 cell = (int2)(frac(pixel * 0.25) * 4.0);
                float threshold = kScreenDoor4x4[cell.x + cell.y * 4] * 0.0625;
                clip(min(saturate(_EffectAlpha) * 1.00001, 1.0) - threshold);

                half3 color = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv * _MainTex_ST.xy + _MainTex_ST.zw).rgb
                            * _Color.rgb * _Intensity_Color;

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

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ZWrite On
            ZTest LEqual
            ColorMask 0
            Cull Off

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW

            float3 _LightDirection;
            float3 _LightPosition;

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float4 uv1 : TEXCOORD1;
                float4 uv2 : TEXCOORD2;
                float4 color : COLOR;
            };

            float4 vert(Attributes v) : SV_POSITION
            {
                float3 positionWS = TransformObjectToWorld(FlutterPosition(v.positionOS.xyz, v.uv1.xyz, v.uv2.w, v.color.b));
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
