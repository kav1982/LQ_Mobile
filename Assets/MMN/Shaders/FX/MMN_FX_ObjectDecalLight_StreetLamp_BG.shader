// Recreation of the shipped MMN/FX/ObjectDecalLight_StreetLamp_BG.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_ObjectDecalLight_StreetLamp_BG.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/Starter/0011.blob chunk 90 into
// _re_work/shader_contracts/MMN_FX_ObjectDecalLight_StreetLamp_BG.asm.txt.
//
// A point-light decal: scene depth is unprojected to world space and lit from
// _LightPositionWS (xyz position, w range). There is no texture and no box clip.
// Attenuation is the URP range window (not squared) over distance squared, capped at 1, times
// a ring over distance/range: smoothstep(_FalloffRange.x, .y) rising and
// smoothstep(_FalloffRange.y, 1) falling, times _EmissionColor.a.
// Shading uses the decal mesh normal, not the scene normal: a wrapped term against the light
// direction plus a term that only opens when the normal faces along the camera axis.
// The result is scaled by (1 - main light luminance)^5, blended to 0.4 by _Global_Raining,
// so the lamp only shows when the main light is dim.
//
// Original LightMode is Decal (a client pass). This project has no Decal renderer feature,
// so the pass is UniversalForward.
//
// _LightPositionWS is written by the client per lamp; materials only carry whatever value was
// last serialized. _Global_Night2Day, _Global_Raining and _Global_GILightMulti are client
// globals and are 0 when unset.
//
// NOT-IMPLEMENTED: FOG_LINEAR (_ReceiveFog has no effect).
Shader "MMN/FX/ObjectDecalLight_StreetLamp_BG"
{
                    Properties
    {
        _EmissionColor ("灯光颜色", Color) = (0,0,0,1)
        [Enum(Always, 0, NightOnly, 1, DayOnly, 2)] _Night2DayEnum ("何时开启灯光", Float) = 0
        _FalloffRange ("光源中心距离（min, max）", Vector) = (0.01,0.06,0,0)
        [Header(Rendering Options)] [Space(10)] [Enum(UnityEngine.Rendering.BlendMode)] _BlendSrc ("Blend Src", Float) = 5
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 1
        [Header(Fog)] [Space(10)] [Toggle] _ReceiveFog ("应用雾", Float) = 1
        [Toggle(_RAYCAST_ON)] _Raycast ("_Raycast", Float) = 1
        _TransitionValue ("Transition 值", Float) = 1
        _RaycastHarftoneClip ("raycastHarftoneClip", Range(0, 1)) = 0
        _RaycastMinimumAlpha ("raycastMinimumAlpha", Range(0, 1)) = 0
        _NearPlaneAlpha ("nearPlaneAlpha", Range(0, 1)) = 0
        _NearPlaneAlphaEdge ("nearPlaneAlphaEdge", Vector) = (0.1,1,2,4)
        [ToggleUI] _NearPlaneInvertDistance ("nearPlaneInvertDistance", Range(0, 1)) = 0
        [ToggleUI] _NearPlaneDitherMode ("nearPlaneDither", Range(0, 1)) = 0
        [ToggleUI] _NearPlaneDirectionMode ("nearPlaneDirectionMode", Range(0, 1)) = 0
        _NearPlaneDirectionValue ("nearPlaneDirectionValue", Vector) = (0,0.5,0,0)
        _LightPositionWS ("xyz: position, w: size", Vector) = (0,0,0,10)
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
            Name "Base"
            Tags { "LightMode" = "UniversalForward" }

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

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "../Include/MMN_FX_Common.hlsl"

            float _Global_Night2Day;
            float _Global_Raining;

            CBUFFER_START(UnityPerMaterial)
                float4 _LightPositionWS;
                float4 _FalloffRange;
                float4 _NearPlaneAlphaEdge;
                float4 _NearPlaneDirectionValue;
                half4 _EmissionColor;
                half _Night2DayEnum;
                half _BlendSrc;
                half _BlendDst;
                half _ReceiveFog;
                half _Raycast;
                half _TransitionValue;
                half _RaycastHarftoneClip;
                half _RaycastMinimumAlpha;
                half _NearPlaneAlpha;
                half _NearPlaneInvertDistance;
                half _NearPlaneDitherMode;
                half _NearPlaneDirectionMode;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 normalWS : TEXCOORD0;
                float4 screenPos : TEXCOORD1;
            };

            Varyings vert(Attributes v)
            {
                Varyings o;
                VertexPositionInputs positions = GetVertexPositionInputs(v.positionOS.xyz);
                o.positionCS = positions.positionCS;
                o.normalWS = TransformObjectToWorldNormal(v.normalOS);
                o.screenPos = positions.positionNDC;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float2 screenUV = i.screenPos.xy / i.screenPos.w;
                float rawDepth = SampleSceneDepth(screenUV);
                float3 positionWS = ComputeWorldSpacePosition(screenUV, rawDepth, UNITY_MATRIX_I_VP);

                half3 emission = _EmissionColor.rgb;
                if (_Night2DayEnum == 1.0h)
                    emission *= abs(1.0h - (half)_Global_Night2Day);
                else if (_Night2DayEnum == 2.0h)
                    emission *= (half)_Global_Night2Day;

                float3 normalWS = normalize(i.normalWS);

                float range2 = _LightPositionWS.w * _LightPositionWS.w;
                float fadeRange2 = min(range2 * -0.36, -0.00001);
                float3 toLight = _LightPositionWS.xyz - positionWS;
                float dist2Raw = dot(toLight, toLight);
                float dist2 = max(dist2Raw, 0.000061);
                float3 lightDir = toLight * rsqrt(dist2);
                float atten = saturate(dist2 * rcp(fadeRange2) - range2 / fadeRange2) * rcp(dist2);
                atten = min(atten, 1.0);

                float dist01 = sqrt(dist2Raw) / _LightPositionWS.w;
                float ring = min(smoothstep(_FalloffRange.x, _FalloffRange.y, dist01),
                                 1.0 - smoothstep(_FalloffRange.y, 1.0, dist01));
                atten *= ring * _EmissionColor.a;

                float3 color = (emission + _Global_GILightMulti.rgb) * atten;
                float wrap = saturate(dot(-normalWS, lightDir) * 0.5 + 0.3);
                float facing = saturate(dot(-normalWS, UNITY_MATRIX_V[2].xyz) * 5.0 - 4.15);
                color = color * wrap + color * facing;

                float dim = 1.0 - dot(_MainLightColor.rgb, float3(0.212673, 0.715152, 0.072175));
                float dim2 = dim * dim;
                dim = max(dim2 * dim2 * dim, 0.0);
                color = max(color, 0.0) * lerp(dim, 0.4, saturate(_Global_Raining));

                half alpha = MMN_NearPlaneFade(positionWS, i.screenPos, _NearPlaneAlpha,
                                               _NearPlaneAlphaEdge, _NearPlaneInvertDistance,
                                               _NearPlaneDirectionMode, _NearPlaneDirectionValue,
                                               _RaycastMinimumAlpha, _NearPlaneDitherMode);
                #ifdef _RAYCAST_ON
                    alpha *= saturate(max(1.0h - _RaycastHarftoneClip, _RaycastMinimumAlpha));
                #endif
                return half4(color, alpha) * _TransitionValue;
            }
            ENDHLSL
        }
    }
    FallBack Off
}
