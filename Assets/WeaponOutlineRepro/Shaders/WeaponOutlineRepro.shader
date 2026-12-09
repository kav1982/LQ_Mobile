Shader "WeaponOutlineRepro/Weapon"
{
    Properties
    {
        [Header(Texture)] _BaseMap ("基础/染色贴图 Base / Dye Map", 2D) = "white" {}
        _TintColor ("整体染色 Tint Color", Color) = (1,1,1,1)
        [Toggle] _IsDyable ("按染色通道解码 Decode Dye Map", Float) = 1
        [Header(Dye Color)] _DyeColor1 ("染色区 1 颜色 Dye Color 1", Color) = (1,1,1,1)
        _DyeColor2 ("染色区 2 颜色 Dye Color 2", Color) = (1,1,1,1)
        _DyeColor3 ("染色区 3 颜色 Dye Color 3", Color) = (1,1,1,1)
        [Header(Emission)] _EmissionMap ("自发光遮罩 (取 R) Emission Map", 2D) = "black" {}
        [HDR] _EmissionColor ("自发光颜色 Emission Color", Color) = (0,0,0,1)
        _EmissionIntensity ("自发光强度 Emission Intensity", Range(0,10)) = 1

        [Header(Weapon Grade Outline)]
        _WeaponGradeColor ("等级描边主色 (A=等级: 4以上发光, 8/9双色波纹) Grade Color", Color) = (1,1,1,0)
        _WeaponGradeColor2 ("等级描边副色 (仅等级8/9) Grade Color 2", Color) = (1,1,1,0)
        _OutlineColorBlendMin ("双色过渡起点 Two-color Blend Min", Float) = 0
        _OutlineColorBlendMax ("双色过渡终点 Two-color Blend Max", Float) = 1
        _HalftoneClip ("网点剔除 (越大描边越稀疏) Halftone Clip", Range(0,1)) = 0
        _OutlineWidth ("描边宽度 (屏幕空间, 0.007≈1080p下4像素) Outline Width", Range(0,0.05)) = 0.007
    }

    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" "Queue"="Geometry" "IgnoreProjector"="True" }
        LOD 300

        HLSLINCLUDE
        #include "Assets/Characters/Infant/Reconstructed/Shaders/InfantReconstructedCommon.hlsl"

        TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
        TEXTURE2D(_EmissionMap); SAMPLER(sampler_EmissionMap);
        TEXTURE2D(_Global_Weapon_Texture); SAMPLER(sampler_Global_Weapon_Texture);

        CBUFFER_START(UnityPerMaterial)
            float4 _BaseMap_ST;
            half4 _TintColor;
            half4 _DyeColor1;
            half4 _DyeColor2;
            half4 _DyeColor3;
            half4 _EmissionColor;
            half _EmissionIntensity;
            half _IsDyable;
            float4 _WeaponGradeColor;
            float4 _WeaponGradeColor2;
            float _OutlineColorBlendMin;
            float _OutlineColorBlendMax;
            float _HalftoneClip;
            float _OutlineWidth;
        CBUFFER_END
        ENDHLSL

        Pass
        {
            Name "Base"
            Tags { "LightMode"="UniversalForward" }
            Cull Back
            ZWrite On

            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 positionWS : TEXCOORD1;
                float3 normalWS : TEXCOORD2;
            };

            Varyings Vert(Attributes input)
            {
                Varyings o;
                o.positionWS = TransformObjectToWorld(input.positionOS.xyz);
                o.positionCS = TransformWorldToHClip(o.positionWS);
                o.normalWS = TransformObjectToWorldNormal(input.normalOS);
                o.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                return o;
            }

            half4 Frag(Varyings input) : SV_Target
            {
                half4 sample = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv);
                half3 decoded = DecodeInfantDyeMap(sample.rgb, _DyeColor1.rgb, _DyeColor2.rgb, _DyeColor3.rgb);
                half3 albedo = lerp(sample.rgb, decoded, saturate(_IsDyable)) * _TintColor.rgb;
                half3 color = albedo * GetInfantLighting(input.normalWS, TransformWorldToShadowCoord(input.positionWS));
                half emissionMask = SAMPLE_TEXTURE2D(_EmissionMap, sampler_EmissionMap, input.uv).r;
                color += emissionMask * _EmissionColor.rgb * _EmissionIntensity;
                return half4(color, 1.0h);
            }
            ENDHLSL
        }

        Pass
        {
            Name "Base_TwoPassOutline"
            Tags { "LightMode"="TwoPassOutline" }
            Cull Front
            ZWrite Off
            ZTest LEqual
            Blend SrcAlpha OneMinusSrcAlpha

            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float4 screenPos : TEXCOORD1;
            };

            static const float kBayer4x4[16] =
            {
                0.058824, 0.529412, 0.176471, 0.647059,
                0.764706, 0.294118, 0.882353, 0.411765,
                0.235294, 0.705882, 0.117647, 0.588235,
                0.941176, 0.470588, 0.823529, 0.352941
            };

            Varyings Vert(Attributes input)
            {
                Varyings o;
                float3 positionWS = TransformObjectToWorld(input.positionOS.xyz);
                float3 normalWS = TransformObjectToWorldNormal(input.normalOS);
                float4 positionCS = TransformWorldToHClip(positionWS);
                // Dither coordinates come from the un-extruded position.
                o.screenPos = ComputeScreenPos(positionCS);

                // Width is in NDC units of half the screen height, independent of distance.
                float2 dirCS = TransformWorldToHClipDir(normalWS).xy;
                float dirLength = length(dirCS);
                dirCS = dirLength > 1e-5 ? dirCS / dirLength : 0;
                dirCS.x *= _ScaledScreenParams.y / _ScaledScreenParams.x;
                positionCS.xy += dirCS * _OutlineWidth * positionCS.w;
                o.positionCS = positionCS;
                o.uv = input.uv;
                return o;
            }

            half SampleWeaponNoise(float2 uv)
            {
                float2 scroll = frac(_Time.y * float2(0.1, -0.2));
                float a = SAMPLE_TEXTURE2D_BIAS(_Global_Weapon_Texture, sampler_Global_Weapon_Texture, uv * 5.0 + scroll.x + 1.0, _GlobalMipBias.x).r;
                float b = SAMPLE_TEXTURE2D_BIAS(_Global_Weapon_Texture, sampler_Global_Weapon_Texture, uv + scroll.y + 1.0, _GlobalMipBias.x).r;
                return max(pow(saturate(a * b), 3.8), 0.02);
            }

            half4 Frag(Varyings input) : SV_Target
            {
                uint2 pixel = (uint2)(input.screenPos.xy / input.screenPos.w * _ScaledScreenParams.xy);
                float keep = min(abs(1.0 - _HalftoneClip), 1.0) - kBayer4x4[(pixel.x & 3) * 4 + (pixel.y & 3)];
                keep = lerp(keep, 1.0, unity_OrthoParams.w);
                clip(keep);

                float grade = _WeaponGradeColor.a;
                if (grade == 8.0 || grade == 9.0)
                {
                    float wave = sin(length(input.uv - 0.5) * 12.0 - 2.0 * _Time.y);
                    float t = smoothstep(_OutlineColorBlendMin, _OutlineColorBlendMax, wave);
                    float3 color = lerp(_WeaponGradeColor.rgb, _WeaponGradeColor2.rgb, t);
                    return half4(color * 4.0, SampleWeaponNoise(input.uv));
                }
                if (grade >= 4.0)
                {
                    return half4(_WeaponGradeColor.rgb * 4.0, SampleWeaponNoise(input.uv));
                }
                return 0;
            }
            ENDHLSL
        }
    }

    CustomEditor "WeaponOutlineRepro.Editor.WeaponOutlineShaderGUI"
}
