// Recreation of the shipped MMN/FX/ObjectDecalLight.
//
// Properties and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_ObjectDecalLight.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/Starter/0011.blob chunk 89 into
// _re_work/shader_contracts/MMN_FX_ObjectDecalLight.asm.txt.
//
// A box decal: scene depth is unprojected to world space, moved into object space and
// discarded outside the unit box [-0.5, 0.5). _BaseMap is read at object XY + 0.5 (no _ST).
// RGB = map * _BaseColor + map * _EmissionColor, the emission term gated by _Night2DayEnum
// (1 NightOnly: * |1 - _Global_Night2Day|, 2 DayOnly: * _Global_Night2Day).
// The whole output, alpha included, is scaled by _TransitionValue.
//
// Original LightMode is Decal (a client pass). This project has no Decal renderer feature,
// so the pass is UniversalForward.
//
// _Global_Night2Day is a client global. Unset it is 0, which reads as night.
//
// NOT-IMPLEMENTED: FOG_LINEAR (_ReceiveFog has no effect).
Shader "MMN/FX/ObjectDecalLight"
{
                    Properties
    {
        [Header(Texture)] [Space(10)] _BaseMap ("灯光 Decal 贴图", 2D) = "white" {}
        _BaseColor ("基础 Tint", Color) = (1,1,1,1)
        _EmissionColor ("灯光颜色", Color) = (0,0,0,1)
        [Enum(Always, 0, NightOnly, 1, DayOnly, 2)] _Night2DayEnum ("何时开启灯光", Float) = 0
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

            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);

            float _Global_Night2Day;

            CBUFFER_START(UnityPerMaterial)
                float4 _NearPlaneAlphaEdge;
                float4 _NearPlaneDirectionValue;
                half4 _BaseColor;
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

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float4 screenPos : TEXCOORD0;
            };

            Varyings vert(float4 positionOS : POSITION)
            {
                Varyings o;
                VertexPositionInputs positions = GetVertexPositionInputs(positionOS.xyz);
                o.positionCS = positions.positionCS;
                o.screenPos = positions.positionNDC;
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                float2 screenUV = i.screenPos.xy / i.screenPos.w;
                float rawDepth = SampleSceneDepth(screenUV);
                float3 positionWS = ComputeWorldSpacePosition(screenUV, rawDepth, UNITY_MATRIX_I_VP);
                float3 positionOS = mul(GetWorldToObjectMatrix(), float4(positionWS, 1.0)).xyz;
                if (!(all(positionOS >= -0.5) && all(positionOS < 0.5)))
                    discard;

                half4 map = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, positionOS.xy + 0.5);
                half alpha = map.a * _BaseColor.a;

                half3 emission = map.rgb * _EmissionColor.rgb;
                half night2Day = (half)_Global_Night2Day;
                if (_Night2DayEnum == 1.0h)
                    emission *= abs(1.0h - night2Day);
                else if (_Night2DayEnum == 2.0h)
                    emission *= night2Day;
                half3 color = map.rgb * _BaseColor.rgb + emission;

                alpha *= MMN_NearPlaneFade(positionWS, i.screenPos, _NearPlaneAlpha,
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
