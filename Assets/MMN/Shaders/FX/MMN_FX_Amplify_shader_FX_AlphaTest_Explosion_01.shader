// Recreation of the shipped MMN/FX/Amplify shader/FX_AlphaTest_Explosion_01.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_AlphaTest_Explosion_01.contract.json).
// The maths is transcribed from the shipped D3D11 bytecode
// (_re_work/shader_contracts/MMN_FX_Amplify_shader_FX_AlphaTest_Explosion_01.asm.txt, dumped
// from AssetPackages/0263.blob chunk 46 after the November repack).
// A noise-displaced fireball mesh: smoke colour burns towards the emissive colour carried in
// the custom vertex streams and cuts out where noise * MainTex.g falls below Custom2.z.
// _EffectAlpha fades it with a 4x4 screen-door clip taken at the undisplaced position.
// BaseSSAOMask is a client-only LightMode; URP never draws it here.
//
// NOT-IMPLEMENTED: the FOG_LINEAR variant (client fog globals divide by zero when unset).
// NOT-IMPLEMENTED: the DEBUG_DISPLAY variant (URP rendering debugger only).
// NOT-IMPLEMENTED: _EmissionColor. It is in the property block but no shipped variant reads it.
Shader "MMN/FX/Amplify shader/FX_AlphaTest_Explosion_01"
{
    Properties
    {
        _EmissionColor ("Emission Color", Color) = (1,1,1,1)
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
        _Main_X_Speed ("Main_X_Speed", Float) = 0
        _Main_Y_Speed ("Main_Y_Speed", Float) = 0
        [Header(Noise Texture)] [Space()] _NoiseTex ("NoiseTex", 2D) = "white" {}
        _Noise_X_Speed ("Noise_X_Speed", Float) = 0
        _Noise_Y_Speed ("Noise_Y_Speed", Float) = 0
        [ToggleUI] [Space()] _Use_WorldLight ("Use_WorldLight", Float) = 0
        [Header(Vertex Offset)] [Space()] _Vertex_Extrude ("Vertex_Extrude", Float) = 0.5
        _Vertex_Suckin ("Vertex_Suckin", Float) = -0.5
        [Header(Mask Texture)] [Space()] _MaskTex ("MaskTex", 2D) = "white" {}
        [ToggleUI] [Header(Fresnel)] [Space()] _Use_Fresnel ("Use_Fresnel", Float) = 0
        _Bias ("Bias", Float) = 0
        _Scale ("Scale", Float) = 1
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        _Power ("Power", Float) = 5
        _EffectAlpha ("EffectAlpha", Float) = 1
        [Header(Color)] [Space()] _SmokeColor ("Smoke Color", Color) = (1,1,1,1)
        [Header(Intensity)] [Space()] _Intensity_Color_Emissive ("Intensity_Color_Emissive", Float) = 1
        _Intensity_Color_Smoke ("Intensity_Color_Smoke", Float) = 1
        _Intensity_Alpha ("Intensity_Alpha", Float) = 1
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 4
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
        #pragma target 4.5
        #define MMN_FX_USE_DEPTH
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
        #include "../Include/MMN_FX_Common.hlsl"

        TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
        TEXTURE2D(_NoiseTex); SAMPLER(sampler_NoiseTex);
        TEXTURE2D(_MaskTex); SAMPLER(sampler_MaskTex);

        CBUFFER_START(UnityPerMaterial)
            float4 _MainTex_ST;
            float4 _NoiseTex_ST;
            float4 _MaskTex_ST;
            float4 _EmissionColor;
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
            float _Main_X_Speed;
            float _Main_Y_Speed;
            float _Noise_X_Speed;
            float _Noise_Y_Speed;
            float _Use_WorldLight;
            float _Vertex_Extrude;
            float _Vertex_Suckin;
            float _Use_Fresnel;
            float _Bias;
            float _Scale;
            float _CullMode;
            float _Power;
            float _EffectAlpha;
            float4 _SmokeColor;
            float _Intensity_Color_Emissive;
            float _Intensity_Color_Smoke;
            float _Intensity_Alpha;
            float _ZTest;
        CBUFFER_END

        float2 NoiseUV(float2 uv, float seed)
        {
            return uv * _NoiseTex_ST.xy + _NoiseTex_ST.zw + seed + MMN_FxTime() * float2(_Noise_X_Speed, _Noise_Y_Speed);
        }

        // Noise blends each vertex between _Vertex_Extrude (noise 0) and 1 - _Vertex_Suckin
        // (noise 1) along the normal, masked by _MaskTex.g. Custom2.w (TEXCOORD1.w) seeds the noise.
        float3 ExplodePosition(float3 positionOS, float3 normalOS, float2 uv, float seed)
        {
            float noise = SAMPLE_TEXTURE2D_LOD(_NoiseTex, sampler_NoiseTex, NoiseUV(uv, seed), 0).g;
            float push = (1.0 - noise) * _Vertex_Extrude + noise * (1.0 - _Vertex_Suckin);
            float mask = SAMPLE_TEXTURE2D_LOD(_MaskTex, sampler_MaskTex, uv * _MaskTex_ST.xy + _MaskTex_ST.zw, 0).g;
            return positionOS + push * normalOS * mask;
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
                float3 normalOS : NORMAL;
                float4 uv0 : TEXCOORD0;
                float4 uv1 : TEXCOORD1;
                float4 color : COLOR;
            };
            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float4 uv0 : TEXCOORD0;
                float4 uv1 : TEXCOORD1;
                float4 screenPos : TEXCOORD2;
                float4 restScreenPos : TEXCOORD3;
                float3 positionWS : TEXCOORD4;
                float3 normalWS : TEXCOORD5;
                float3 normalOS : TEXCOORD6;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                VertexPositionInputs p = GetVertexPositionInputs(ExplodePosition(v.positionOS.xyz, v.normalOS, v.uv0.xy, v.uv1.w));
                o.positionCS = p.positionCS;
                o.positionWS = p.positionWS;
                o.screenPos = p.positionNDC;
                o.restScreenPos = GetVertexPositionInputs(v.positionOS.xyz).positionNDC;
                o.normalWS = TransformObjectToWorldNormal(v.normalOS);
                o.normalOS = v.normalOS;
                o.uv0 = v.uv0;
                o.uv1 = v.uv1;
                o.color = v.color;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float t = MMN_FxTime();
                half noise = SAMPLE_TEXTURE2D(_NoiseTex, sampler_NoiseTex, NoiseUV(i.uv0.xy, i.uv1.w)).g;
                half smokeAlpha = i.color.a * _SmokeColor.a;

                // World-light shading adds the scalar (1 - noise) to the object-space normal before
                // the dot product; kept as the shipped program has it.
                half flatShade = min(max(smokeAlpha, 1.0h - noise), 1.0h);
                half3 lightVec = (1.0h - noise) + i.normalOS;
                half litShade = min(max(smokeAlpha, saturate(dot(lightVec, normalize(_MainLightPosition.xyz)))), 1.0h);
                half shade = lerp(flatShade, litShade, _Use_WorldLight);

                float3 viewDirWS = normalize(_WorldSpaceCameraPos - i.positionWS);
                half fresnel = _Scale * pow(max(1.0h - dot(i.normalWS, viewDirWS), 0.0001h), _Power) + _Bias;
                fresnel = lerp(1.0h, fresnel, _Use_Fresnel);

                float2 mainUV = i.uv0.xy * _MainTex_ST.xy + _MainTex_ST.zw + t * float2(_Main_X_Speed, _Main_Y_Speed);
                half main = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, mainUV).g;
                half shape = noise * main;

                // Custom1.zw + Custom2.x is the emissive colour, Custom2.y the burn threshold and
                // Custom2.z the cut-out threshold.
                half3 smoke = shade * i.color.rgb * _Intensity_Color_Smoke * _SmokeColor.rgb;
                half3 emissive = half3(i.uv0.zw, i.uv1.x) * _Intensity_Color_Emissive;
                half burn = saturate((shape - (half)i.uv1.y) / (1.0001h - (half)i.uv1.y) * _Intensity_Alpha * fresnel);
                half3 color = lerp(smoke, emissive, burn);
                clip(shape - (half)i.uv1.z);

                float2 pixel = i.restScreenPos.xy / i.restScreenPos.w * _ScaledScreenParams.xy;
                if (_ProjectionParams.x < 0.0)
                    pixel.y = _ScaledScreenParams.y - pixel.y;
                uint2 cell = (uint2)(frac(pixel * 0.25) * 4.0);
                float threshold = kScreenDoor4x4[min(cell.x + cell.y * 4, 15u)] * 0.0625;
                clip(min(saturate(_EffectAlpha) * 1.00001, 1.0) - threshold);

                half alpha = shape;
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

        Pass
        {
            Name "BaseSSAOMask"
            Tags { "LightMode" = "BaseSSAOMask" }
            Blend One Zero
            ZWrite Off
            ZTest [_ZTest]
            Cull [_CullMode]

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            struct Attributes { float4 positionOS : POSITION; float3 normalOS : NORMAL; float2 uv0 : TEXCOORD0; float4 uv1 : TEXCOORD1; };

            float4 vert(Attributes v) : SV_POSITION
            {
                return TransformObjectToHClip(ExplodePosition(v.positionOS.xyz, v.normalOS, v.uv0, v.uv1.w));
            }

            half4 frag() : SV_Target
            {
                return 1;
            }
            ENDHLSL
        }
    }
    FallBack Off
}
