// Recreation of the shipped MMN/FX/SimpleLit_Prop_Dissolve.
//
// Properties, tags and render states follow the extracted contract
// (Contracts/Original/MMN_FX_SimpleLit_Prop_Dissolve.contract.json).
// Maths are read from the shader in AssetPackages/0387.blob chunk 305; its D3D11 bytecode is
// dumped into _re_work/shader_contracts/MMN_FX_SimpleLit_Prop_Dissolve.asm.txt.
//
// Lit opaque prop that dissolves along an object-space direction.
// Albedo: BaseMap tinted by _BaseColor (_AlbedoTintStrength), times vertex colour weighted by
// _VertexColorWeight. Weather: snow cover and rain ripples, both read from _Global_Texture.
// Lighting is the client's own model, not URP SimpleLit:
//   ambient = SH * _Global_GILightMulti, plus a _Global_SkyColorTop boost when looking down
//   light   = albedo * N.L * colour * distance attenuation * saturate((1 - N.L) + shadow)
//   where shadow is min(shadow map, cloud shadow) for the main light. The additional light loop
//   reuses the main light's (1 - N.L), and its sum is scaled back to a peak of 1.5.
// A contact shadow darkens the surface within sqrt(0.3) of _Global_pos.
// Dissolve: field = (dot(positionOS, dir) + _DissolveAmount) * _NoiseTexScale + triplanar noise.
// Three smoothsteps of that field give the edge colour, the body colour and the alpha that is
// clipped against _NoiseCutoff. _RaycastHarftoneClip and unity_LODFade clip through a dither.
//
// The light list, shadow sampling, cookies and light-layer test are the project's URP 14
// library calls. The shipped program was built against an older URP: one 5x5 tent filter for
// soft shadows and a mesh layer mask of 8 bits.
//
// Client globals are declared without defaults; unset they read as zero, which leaves the
// ambient term black and switches snow, rain, cloud and contact shadow off.
//
// ShadowCaster, DepthOnly, SSAODepthOnly: Cull [_Cull] with no _Cull property, as shipped.
//
// DepthOnly and SSAODepthOnly run the same programs; only ColorMask differs. Their vertex stage
// adds a wind sway and a push away from _Global_pos, both scaled by
// 1 - saturate(color.a + _VertexAniOn), which ForwardLit does not have. Their fragment stage does
// not clip the dissolve, as shipped, so dissolved parts still write depth. The halftone there is
// radial and compared with _Cutoff, unlike ForwardLit's. The wind texture is unnamed in the dump;
// it is taken as _Global_Texture.g because its UV matches the cloud shadow UV.
//
// NOT-IMPLEMENTED: FOG_LINEAR. DEBUG_DISPLAY. _MAIN_LIGHT_SHADOWS_SCREEN and _RECEIVE_SHADOWS_OFF are in the
// shipped keyword list but no shipped variant uses them. _BackFaceNormalturn, _ShowVertexColor,
// _RampY, _ReceiveShadows, _QueueOffset and _Customdata are not read by any shipped program.
Shader "MMN/FX/SimpleLit_Prop_Dissolve"
{
    Properties
    {
        [Toggle] _ALPHATEST ("알파테스트", Float) = 0
        [Toggle] _BackFaceNormalturn ("백페이스 노말을 돌려서 뒷면도 노말을 앞으로 생성한다", Float) = 0
        _RaycastHarftoneClip ("레이케스트 하프톤 클립", Range(0, 1)) = 0
        _VertexColorWeight ("버텍스 칼라 영향력 가중치", Range(0, 1)) = 1
        [Toggle] _ShowVertexColor ("Show Vertex Color(확인용)", Float) = 0
        _BaseMap ("Base Map (RGB) Smoothness / Alpha (A)", 2D) = "white" {}
        _BaseColor ("Base Tint", Color) = (1,1,1,1)
        _AlbedoTintStrength ("Albedo Tint Strength", Range(-1, 1)) = 0
        _Cutoff ("Alpha Clipping", Range(0, 1)) = 0.5
        _RampY ("RampY", Range(0, 1)) = 0.5
        [ToggleUI] _ReceiveShadows ("Receive Shadows", Float) = 1
        _QueueOffset ("Queue offset", Float) = 0
        [Header(Stencil Options)] [Space] _StencilRef ("Stencil Ref", Float) = 0
        [MaterialEnum(UnityEngine.Rendering.CompareFunction)] _StencilComp ("Stencil Comp", Float) = 0
        [MaterialEnum(UnityEngine.Rendering.StencilOp)] _StencilPass ("Stencil Pass", Float) = 0
        [Header(Dissolve Options)] _DissolveAmount ("디졸브 진행도", Range(-30, 30)) = 0
        _DissolveDirection ("디졸브 진행방향", Vector) = (0,-1,0,0)
        [Toggle(_CUSTOMDATA_ON)] _Customdata ("커스텀 데이터 적용", Float) = 0
        _NoiseTex ("디졸브 텍스쳐", 2D) = "white" {}
        _NoiseTexScale ("디졸브 텍스쳐의 크기", Range(0.1, 10)) = 4
        [Toggle] _NoiseCutoff ("디졸브 컷오프를 켤까요?", Float) = 1
        _NoiseCutoffSmoothness ("컷오프의 부드러움", Range(0, 0.5)) = 0.1
        _DissolveColor ("디졸브 색상", Color) = (0,0,0,0)
        _DissolveWidth ("디졸브 두께", Range(0, 5)) = 1
        _DissolveEdgeColor ("디졸브 경계의 색상", Color) = (1,1,1,1)
        _DissolveEdgeWidth ("디졸브 경계의 두께", Range(0, 0.5)) = 0.2
        _VertexAniOn ("버텍스 애니를 켠다", Float) = 1
        _WindMultiply ("_WindMultiply", Float) = 0
        _WindSpeedMultiply ("_WindSpeedMultiply", Float) = 0
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "IgnoreProjector" = "True"
            "RenderPipeline" = "UniversalPipeline"
            "ShaderModel" = "4.5"
            "UniversalMaterialType" = "SimpleLit"
        }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
        TEXTURE2D(_NoiseTex); SAMPLER(sampler_NoiseTex);

        CBUFFER_START(UnityPerMaterial)
            float4 _BaseMap_ST;
            float4 _NoiseTex_ST;
            half4 _BaseColor;
            float4 _DissolveDirection;
            half4 _DissolveColor;
            half4 _DissolveEdgeColor;
            half _ALPHATEST;
            half _BackFaceNormalturn;
            half _RaycastHarftoneClip;
            half _VertexColorWeight;
            half _ShowVertexColor;
            half _AlbedoTintStrength;
            half _Cutoff;
            half _RampY;
            half _ReceiveShadows;
            half _QueueOffset;
            half _StencilRef;
            half _StencilComp;
            half _StencilPass;
            float _DissolveAmount;
            half _Customdata;
            float _NoiseTexScale;
            half _NoiseCutoff;
            float _NoiseCutoffSmoothness;
            float _DissolveWidth;
            float _DissolveEdgeWidth;
            half _VertexAniOn;
            half _WindMultiply;
            half _WindSpeedMultiply;
        CBUFFER_END

        // n/17 ordered dither, the immediate constant buffer of the shipped programs.
        static const float PropDither4x4[16] =
        {
             1.0 / 17.0,  9.0 / 17.0,  3.0 / 17.0, 11.0 / 17.0,
            13.0 / 17.0,  5.0 / 17.0, 15.0 / 17.0,  7.0 / 17.0,
             4.0 / 17.0, 12.0 / 17.0,  2.0 / 17.0, 10.0 / 17.0,
            16.0 / 17.0,  8.0 / 17.0, 14.0 / 17.0,  6.0 / 17.0
        };

        half PropDither(float4 screenPos)
        {
            uint2 pixel = (uint2)(screenPos.xy / screenPos.w * _ScaledScreenParams.xy);
            return PropDither4x4[((pixel.x & 3) << 2) | (pixel.y & 3)];
        }

        // LOD cross-fade without the LOD_FADE_CROSSFADE keyword: unity_LODFade.x is read as is.
        void PropLodDitherClip(half dither)
        {
            UNITY_BRANCH
            if (unity_LODFade.x != 0.0)
            {
                float fade = unity_LODFade.x > 0.0 ? unity_LODFade.x : unity_LODFade.x + 1.0;
                clip(fade + 0.5 - pow(dither, 0.25));
            }
        }

        // Negative ahead of the dissolve front, positive behind it. normalWS is the interpolated
        // normal, not renormalised.
        float PropDissolveField(float3 positionOS, float3 positionWS, float3 normalWS)
        {
            float front = dot(positionOS, normalize(_DissolveDirection.xyz)) + _DissolveAmount;

            half noiseX = SAMPLE_TEXTURE2D_LOD(_NoiseTex, sampler_NoiseTex,
                                               positionWS.zy * _NoiseTex_ST.xy + _NoiseTex_ST.zw, 0).r;
            half noiseY = SAMPLE_TEXTURE2D_LOD(_NoiseTex, sampler_NoiseTex,
                                               positionWS.xz * _NoiseTex_ST.xy + _NoiseTex_ST.zw, 0).r;
            half noiseZ = SAMPLE_TEXTURE2D_LOD(_NoiseTex, sampler_NoiseTex,
                                               positionWS.xy * _NoiseTex_ST.xy + _NoiseTex_ST.zw, 0).r;
            float3 weight = abs(normalWS) / (abs(normalWS.x) + abs(normalWS.y) + abs(normalWS.z));

            return front * _NoiseTexScale
                 + (noiseX * weight.x + noiseY * weight.y + noiseZ * weight.z);
        }

        // Client globals. _Global_Texture is one shared noise atlas: R cloud / snow / rain
        // coverage, G wind, B rain ripples, A snow colour.
        TEXTURE2D(_Global_Texture); SAMPLER(sampler_Global_Texture);
        float _Global_WindUV;
        float4 _Global_pos;
        float _Global_CloudScale;

        struct DepthAttributes
        {
            float4 positionOS : POSITION;
            float2 uv : TEXCOORD0;
            float4 color : COLOR;
        };

        struct DepthVaryings
        {
            float4 positionCS : SV_POSITION;
            float2 uv : TEXCOORD0;
            float4 screenPos : TEXCOORD1;
        };

        DepthVaryings vertDepth(DepthAttributes v)
        {
            DepthVaryings o = (DepthVaryings)0;
            float3 positionWS = TransformObjectToWorld(v.positionOS.xyz);

            float windUV = IsNaN(_Global_WindUV) ? 0.0 : _Global_WindUV * _WindSpeedMultiply;
            float2 noiseUV = positionWS.xz * (_Global_CloudScale * _WindMultiply * 0.01) + windUV;
            float wind = SAMPLE_TEXTURE2D_LOD(_Global_Texture, sampler_Global_Texture, noiseUV, 0).g * 2.0 - 1.0;
            float aniMask = 1.0 - saturate(v.color.a + _VertexAniOn);
            positionWS += wind * aniMask * 0.15;

            float3 toActor = _Global_pos.xyz - positionWS;
            toActor.y += 0.5;
            toActor.y -= clamp(toActor.y, -0.5, 0.5);
            float push = 1.0 - pow(min(dot(toActor, toActor) * 10000.0, 1.0), 0.7);
            positionWS.xz += aniMask * (push * (positionWS.xz - _Global_pos.xz));

            o.positionCS = TransformWViewToHClip(TransformWorldToView(positionWS));
            o.uv = v.uv * _BaseMap_ST.xy + _BaseMap_ST.zw;
            o.screenPos = ComputeScreenPos(o.positionCS);
            return o;
        }

        half4 fragDepth(DepthVaryings i) : SV_Target
        {
        #if defined(_ALPHATEST_ON)
            clip(SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv).a * _BaseColor.a - _Cutoff);
        #endif

            float2 screenUV = i.screenPos.xy / i.screenPos.w;
            float radius = min(length(screenUV - 0.5), 1.0);
            float halftone = pow(radius, 1.5) - _RaycastHarftoneClip * 2.0 + 2.0;
            half dither = PropDither(i.screenPos);
            clip(saturate(halftone - dither) - _Cutoff);

            UNITY_BRANCH
            if (unity_LODFade.x != 0.0)
            {
                float fade = unity_LODFade.x > 0.0 ? unity_LODFade.x : unity_LODFade.x + 1.0;
                clip(fade - dither);
            }
            return 1;
        }
        ENDHLSL

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }

            Blend One Zero
            ZWrite On
            ZTest LEqual
            Cull Back

            Stencil
            {
                Ref [_StencilRef]
                Comp [_StencilComp]
                Pass [_StencilPass]
            }

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE
            #pragma multi_compile _ _ADDITIONAL_LIGHTS_VERTEX _ADDITIONAL_LIGHTS
            #pragma multi_compile _ _LIGHT_LAYERS
            #pragma multi_compile_fragment _ _ADDITIONAL_LIGHT_SHADOWS
            #pragma multi_compile_fragment _ _SHADOWS_SOFT
            #pragma multi_compile_fragment _ _LIGHT_COOKIES
            #pragma shader_feature_local_fragment _ALPHATEST_ON
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            float _Global_CloudDensity;
            float _Global_CloudEdgeHardness;
            float4 _Global_GILightMulti;
            float _Global_ContactShadowStrength;
            float _Global_Snow;
            float _Global_Raining;
            float4 _Global_SkyColorTop;

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv : TEXCOORD0;
                float4 color : COLOR;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 positionWS : TEXCOORD2;
                float3 positionOS : TEXCOORD3;
                float3 normalWS : TEXCOORD4;
            #if defined(_ADDITIONAL_LIGHTS_VERTEX)
                half3 vertexLight : TEXCOORD5;
            #endif
            #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                float4 shadowCoord : TEXCOORD6;
            #endif
                float4 screenPos : TEXCOORD7;
                half3 vertexSH : TEXCOORD9;
                float4 color : COLOR;
            };

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;
                VertexPositionInputs p = GetVertexPositionInputs(v.positionOS.xyz);
                half3 normalWS = TransformObjectToWorldNormal(v.normalOS);

                o.positionCS = p.positionCS;
                o.uv = v.uv * _BaseMap_ST.xy + _BaseMap_ST.zw;
                o.positionWS = p.positionWS;
                o.positionOS = v.positionOS.xyz;
                o.normalWS = NormalizeNormalPerVertex(normalWS);
                o.screenPos = p.positionNDC;
                o.vertexSH = SampleSH(o.normalWS);
                o.color = v.color;

            #if defined(_ADDITIONAL_LIGHTS_VERTEX)
                uint meshLayers = GetMeshRenderingLayer();
                uint lightCount = GetAdditionalLightsCount();
                half3 vertexLight = 0.0h;
                for (uint li = 0u; li < lightCount; ++li)
                {
                    Light light = GetAdditionalLight(li, p.positionWS);
                #if defined(_LIGHT_LAYERS)
                    if (IsMatchingLightLayer(light.layerMask, meshLayers))
                #endif
                    {
                        half3 lightColor = light.color * light.distanceAttenuation;
                        vertexLight += lightColor * pow(saturate(dot(normalWS, light.direction)), 0.45) * 0.45;
                    }
                }
                o.vertexLight = vertexLight;
            #endif

            #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                o.shadowCoord = TransformWorldToShadowCoord(p.positionWS);
            #endif
                return o;
            }

            half PropCloudShadow(float3 positionWS)
            {
                float windUV = IsNaN(_Global_WindUV) ? 0.0 : _Global_WindUV;
                float2 uv = positionWS.xz * _Global_CloudScale * 0.001 + windUV;
                half cloud = SAMPLE_TEXTURE2D(_Global_Texture, sampler_Global_Texture, uv).r;
                cloud = pow(saturate(cloud + _Global_CloudDensity), _Global_CloudEdgeHardness);
                return unity_OrthoParams.w == 1.0 ? 1.0h : cloud;
            }

            // One ring layer: the mask picks where drops land, the second lookup is the same
            // channel read at the swapped, time-scrolled UV.
            half PropRainRipple(float2 uv, float phase)
            {
                half mask = SAMPLE_TEXTURE2D(_Global_Texture, sampler_Global_Texture, uv).b;
                float2 ringUV = uv.yx + pow(saturate(mask), 0.45) * 0.2 + frac(_Time.x * 5.0 + phase);
                half ring = SAMPLE_TEXTURE2D(_Global_Texture, sampler_Global_Texture, ringUV).b;
                return step(0.25h, (ring * ring) * (mask * mask));
            }

            half PropContactShadow(float3 positionWS, float4 shadowCoord, half mainLightVisible)
            {
                float3 toActor = _Global_pos.xyz - positionWS;
                toActor.y -= clamp(toActor.y, -1.7, -0.2);
                float distSq = dot(toActor, toActor);
                if (distSq >= 0.3)
                    return 1.0h;

                half lit = saturate(min(PropCloudShadow(positionWS), MainLightRealtimeShadow(shadowCoord)));
                lit *= mainLightVisible;
                half fade = saturate(lit * 0.3h + pow(min(distSq * 3.333333, 1.0), 0.4));
                return IsNaN(_Global_ContactShadowStrength)
                    ? 1.0h
                    : lerp(1.0h, fade, (half)_Global_ContactShadowStrength);
            }

            half4 frag(Varyings i) : SV_Target
            {
                half4 baseTex = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv);
                half tint = saturate(_AlbedoTintStrength);
                half3 tinted = lerp(baseTex.rgb, _BaseColor.rgb, tint) * _BaseColor.rgb;
                half3 untinted = baseTex.rgb * _BaseColor.rgb * (_AlbedoTintStrength + 1.0h) * (1.0h - tint);
                half3 albedo = saturate(tinted * tint + untinted);
                albedo *= saturate((1.0h - _VertexColorWeight) + i.color.rgb);

            #if defined(_ALPHATEST_ON)
                clip(baseTex.a * _BaseColor.a - _Cutoff);
            #endif

                // Raycast halftone: a dithered hole that opens from the screen edges inwards.
                // The last factor reads screenPos.y before the perspective divide, as shipped.
                float2 centered = i.screenPos.xy / i.screenPos.w - 0.5;
                float2 aspectUV = _ScaledScreenParams.x < _ScaledScreenParams.y
                    ? float2(centered.x, centered.y * (_ScaledScreenParams.y / _ScaledScreenParams.x))
                    : float2(centered.x * (_ScaledScreenParams.x / _ScaledScreenParams.y), centered.y);
                aspectUV *= 1.5;
                float vignette = dot(aspectUV, aspectUV);
                vignette = saturate(vignette * vignette * (1.0 - i.screenPos.y * i.screenPos.y));
                half dither = PropDither(i.screenPos);
                clip(saturate(vignette - _RaycastHarftoneClip * 1.5 + 1.5 - dither) - 0.1);

                half3 viewDirWS = SafeNormalize(GetWorldSpaceNormalizeViewDir(i.positionWS));
                half3 normalWS = normalize(i.normalWS);

                PropLodDitherClip(dither);

                // Snow settles on up-facing surfaces whose probe lighting is bright enough.
                half snowNoise = SAMPLE_TEXTURE2D(_Global_Texture, sampler_Global_Texture, i.positionWS.xz * 0.015).r;
                half4 snowTex = SAMPLE_TEXTURE2D(_Global_Texture, sampler_Global_Texture, i.positionWS.xz * 0.1);
                half snowNoise5 = snowNoise * snowNoise;
                snowNoise5 *= snowNoise5;
                snowNoise5 *= snowNoise;
                half snow = step(1.1h - (half)_Global_Snow, saturate(snowNoise * snowTex.r + snowNoise5));
                snow *= step(0.4h, saturate((half)i.normalWS.y));
                half3 snowColor = lerp(snowTex.aaa, albedo, 0.1h);
                albedo += step(0.7h, i.vertexSH.x) * ((snowColor - albedo) * snow);

                half3 gi = i.vertexSH * (half3)_Global_GILightMulti.rgb;
                half3 skyTop = (half3)_Global_SkyColorTop.rgb;
                half lookDown = saturate(1.0h - viewDirWS.y);
                half3 ambient = gi * albedo
                              + saturate(albedo * gi * saturate(lookDown * skyTop) * (skyTop * skyTop * skyTop));

            #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                float4 shadowCoord = i.shadowCoord;
            #elif defined(MAIN_LIGHT_CALCULATE_SHADOWS)
                float4 shadowCoord = TransformWorldToShadowCoord(i.positionWS);
            #else
                float4 shadowCoord = float4(0, 0, 0, 0);
            #endif

                uint meshLayers = GetMeshRenderingLayer();
                Light mainLight = GetMainLight(shadowCoord, i.positionWS, half4(1, 1, 1, 1));
                half ndl = saturate(dot(mainLight.direction, normalWS));
                half unlitSide = 1.0h - ndl;

                half3 direct = 0.0h;
            #if defined(_LIGHT_LAYERS)
                if (IsMatchingLightLayer(mainLight.layerMask, meshLayers))
            #endif
                {
                    half cloud = 1.0h;
                    if (unlitSide < 1.0h)
                        cloud = PropCloudShadow(i.positionWS);
                    half atten = saturate(unlitSide + min(mainLight.shadowAttenuation, cloud));
                    atten *= mainLight.distanceAttenuation;
                    direct = albedo * (ndl * (atten * mainLight.color));
                }

                half3 additional = 0.0h;
            #if defined(_ADDITIONAL_LIGHTS)
                uint lightCount = GetAdditionalLightsCount();
                for (uint li = 0u; li < lightCount; ++li)
                {
                    Light light = GetAdditionalLight(li, i.positionWS, half4(1, 1, 1, 1));
                #if defined(_LIGHT_LAYERS)
                    if (IsMatchingLightLayer(light.layerMask, meshLayers))
                #endif
                    {
                        // unlitSide is the main light's term here too, as shipped.
                        half atten = saturate(unlitSide + min(light.shadowAttenuation, 1.0h));
                        atten *= light.distanceAttenuation;
                        additional += albedo * (saturate(dot(normalWS, light.direction)) * (atten * light.color));
                    }
                }
                half peak = max(max(additional.b, additional.g), additional.r);
                additional *= peak > 1.5h ? 1.5h / peak : 1.0h;
            #elif defined(_ADDITIONAL_LIGHTS_VERTEX)
                additional = i.vertexLight * albedo;
            #endif

                half3 color = additional + (direct + ambient);

                // Rain: the wet look is (c * c + c) / 2, with ripple rings added on top.
                half3 wet = (color * color + color) * 0.5h;
                half up = (half)i.normalWS.y * (half)i.normalWS.y;
                half ripples = up * PropRainRipple(i.positionWS.xz * 0.245, 0.0)
                             + up * PropRainRipple((i.positionWS.xz + 0.3) * 0.35, 0.3)
                             + up * PropRainRipple((i.positionWS.xz * 1.2 + 0.6) * 0.35, 0.6);
                ripples *= step(0.85h, i.vertexSH.x);
                wet += ripples * wet;
                half rainNoise = SAMPLE_TEXTURE2D(_Global_Texture, sampler_Global_Texture, i.positionWS.xz * 0.02).r;
                color = lerp(color, wet, smoothstep(0.0, 0.3, (half)_Global_Raining - rainNoise));

                float field = PropDissolveField(i.positionOS, i.positionWS, i.normalWS);
                float smoothness = max(_NoiseCutoffSmoothness, 0.0001);
                half edge = smoothstep(0.0, smoothness, -field);
                half body = smoothstep(0.0, smoothness, min(_DissolveWidth, _DissolveEdgeWidth) - field);
                half alpha = smoothstep(0.0, smoothness,
                                        min(_DissolveWidth + _DissolveEdgeWidth, _DissolveWidth) - field);
                color = lerp(_DissolveEdgeColor.rgb, color, edge);
                color = lerp(_DissolveColor.rgb, color, body);
                clip(alpha - _NoiseCutoff);

                color *= PropContactShadow(i.positionWS, shadowCoord, mainLight.distanceAttenuation);
                return half4(color, alpha);
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }

            ColorMask 0
            ZWrite On
            ZTest LEqual
            Cull [_Cull]

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vertShadow
            #pragma fragment fragShadow
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW
            #pragma shader_feature_local_fragment _ALPHATEST_ON
            #include "Packages/com.unity.render-pipelines.core/ShaderLibrary/CommonMaterial.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            float3 _LightDirection;
            float3 _LightPosition;

            struct ShadowAttributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct ShadowVaryings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 positionOS : TEXCOORD2;
                float3 positionWS : TEXCOORD3;
                float4 screenPos : TEXCOORD4;
                float3 normalWS : TEXCOORD5;
            };

            ShadowVaryings vertShadow(ShadowAttributes v)
            {
                ShadowVaryings o = (ShadowVaryings)0;
                float3 positionWS = TransformObjectToWorld(v.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(v.normalOS);

            #if defined(_CASTING_PUNCTUAL_LIGHT_SHADOW)
                float3 lightDirectionWS = normalize(_LightPosition - positionWS);
            #else
                float3 lightDirectionWS = _LightDirection;
            #endif

                float4 positionCS = TransformWorldToHClip(ApplyShadowBias(positionWS, normalWS, lightDirectionWS));
            #if UNITY_REVERSED_Z
                positionCS.z = min(positionCS.z, UNITY_NEAR_CLIP_VALUE);
            #else
                positionCS.z = max(positionCS.z, UNITY_NEAR_CLIP_VALUE);
            #endif

                o.positionCS = positionCS;
                o.uv = v.uv * _BaseMap_ST.xy + _BaseMap_ST.zw;
                o.positionOS = v.positionOS.xyz;
                o.positionWS = positionWS;
                o.screenPos = ComputeScreenPos(positionCS);
                o.normalWS = normalWS;
                return o;
            }

            half4 fragShadow(ShadowVaryings i) : SV_Target
            {
                // No 0.0001 floor on the smoothness in this pass, as shipped.
                float field = PropDissolveField(i.positionOS, i.positionWS, i.normalWS);
                half alpha = smoothstep(0.0, _NoiseCutoffSmoothness,
                                        min(_DissolveWidth + _DissolveEdgeWidth, _DissolveWidth) - field);
                clip(alpha - _NoiseCutoff);

                PropLodDitherClip(PropDither(i.screenPos));

            #if defined(_ALPHATEST_ON)
                clip(SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv).a * _BaseColor.a - _Cutoff);
            #endif
                return 0;
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode" = "DepthOnly" }

            ColorMask 0
            ZWrite On
            ZTest LEqual
            Cull [_Cull]

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vertDepth
            #pragma fragment fragDepth
            #pragma shader_feature_local_fragment _ALPHATEST_ON
            ENDHLSL
        }

        Pass
        {
            Name "SSAODepthOnly"
            Tags { "LightMode" = "SSAODepthOnly" }

            ZWrite On
            ZTest LEqual
            Cull [_Cull]

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vertDepth
            #pragma fragment fragDepth
            #pragma shader_feature_local_fragment _ALPHATEST_ON
            ENDHLSL
        }
    }
    FallBack Off
}
