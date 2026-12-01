// Recreation of the shipped MMN/FX/Amplify shader/FX_Opaque_Rim.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Opaque_Rim.contract.json).
// The maths is transcribed from the shipped D3D11 bytecode
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_Opaque_Rim.asm.txt, dumped from
// AssetPackages/Starter/0011.blob chunk 82 after the November repack).
// The shipped rim dots the world-space view direction with the untransformed object-space
// normal; that is kept so rotated meshes rim the same way as in the game.
// _RimnAddMult blends between adding the rim and multiplying the base by it. _EffectAlpha
// fades the mesh with a 4x4 ordered screen-door clip; the texture alpha is never read.
//
// NOT-IMPLEMENTED: the FOG_LINEAR variant (client fog globals divide by zero when unset).
// NOT-IMPLEMENTED: the DEBUG_DISPLAY variant (URP rendering debugger only).
// NOT-IMPLEMENTED: _AlphaCutoff and _EmissionColor. Both are in the property block but no
//                  shipped variant reads them.
Shader "MMN/FX/Amplify shader/FX_Opaque_Rim"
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
        _XSpeed ("X Speed", Float) = 0
        _YSpeed ("Y Speed", Float) = 0
        _Twist ("Twist", Float) = 0
        [Header(Rim Light)] [Space()] _RimColor ("Rim Color", Color) = (1,1,1,0)
        _RimPower1 ("Rim Power", Float) = 1
        [ToggleUI] _RimnAddMult ("Rimn Add/Mult", Float) = 0
        [ToggleUI] _OneMinus ("One Minus", Float) = 0
        [Header(Intensity)] [Space()] _Intensity_Color ("Intensity_Color", Float) = 1
        _EffectAlpha ("EffectAlpha", Float) = 1
        _Color ("Color", Color) = (1,1,1,1)
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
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

        CBUFFER_START(UnityPerMaterial)
            float4 _MainTex_ST;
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
            float _XSpeed;
            float _YSpeed;
            float _Twist;
            float4 _RimColor;
            float _RimPower1;
            float _RimnAddMult;
            float _OneMinus;
            float _Intensity_Color;
            float _EffectAlpha;
            float4 _Color;
            float _CullMode;
            float _ZTest;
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

            struct Attributes { float4 positionOS : POSITION; float3 normalOS : NORMAL; float4 uv0 : TEXCOORD0; float4 color : COLOR; };
            struct Varyings { float4 positionCS : SV_POSITION; float4 uv0 : TEXCOORD0; float4 screenPos : TEXCOORD1; float3 positionWS : TEXCOORD2; float3 normalOS : TEXCOORD3; float4 color : COLOR; };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                VertexPositionInputs p = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = p.positionCS;
                o.positionWS = p.positionWS;
                o.screenPos = p.positionNDC;
                o.normalOS = v.normalOS;
                o.uv0 = v.uv0;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float2 mainUV = i.uv0.xy * _MainTex_ST.xy + _MainTex_ST.zw;
                mainUV.y += mainUV.x * _Twist;
                mainUV += MMN_FxTime() * float2(_XSpeed, _YSpeed);
                half3 base = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV).rgb * i.color.rgb * _Intensity_Color;

                float3 viewDirWS = normalize(_WorldSpaceCameraPos - i.positionWS);
                half facing = dot(viewDirWS, i.normalOS);
                facing = saturate(facing + _OneMinus * (1.0h - 2.0h * facing));
                half rim = min(pow(1.0h - facing, _RimPower1), 1.0h) * i.color.a;
                half3 rimColor = rim * _RimColor.rgb;

                half3 added = base * _Color.rgb + rimColor;
                half3 multiplied = base * _Color.rgb * rimColor;
                half3 color = lerp(added, multiplied, _RimnAddMult);

                float2 pixel = i.screenPos.xy / i.screenPos.w * _ScreenParams.xy;
                if (_ProjectionParams.x < 0.0)
                    pixel.y = _ScreenParams.y - pixel.y;
                int2 cell = (int2)fmod(pixel, 4.0);
                float threshold = kScreenDoor4x4[cell.x + cell.y * 4] * 0.0625;
                clip(min(saturate(_EffectAlpha) * 1.00001, 1.0) - threshold);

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

            struct Attributes { float4 positionOS : POSITION; float3 normalOS : NORMAL; };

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
