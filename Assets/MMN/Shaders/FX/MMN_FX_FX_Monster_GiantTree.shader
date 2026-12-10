// Recreation of the shipped MMN/FX/FX_Monster_GiantTree.
//
// Properties, tags and render states follow the extracted contract
// (_re_work/shader_contracts/MMN_FX_FX_Monster_GiantTree.contract.json).
// Maths are transcribed from the D3D11 bytecode dumped from
// AssetPackages/Starter/0018.blob chunk 78 into
// _re_work/shader_contracts/MMN_FX_FX_Monster_GiantTree.asm.txt.
//
// The original ships a LOD 300 and a LOD 100 SubShader with instruction-identical programs,
// so both passes share the Shader-level HLSLINCLUDE. The _ADDITIONAL_LIGHTS* variants compile
// to the same fragment code (no additional light loop); _LIGHT_COOKIES multiplies the main
// light colour by the main-light cookie at the world position; _LIGHT_LAYERS is always on
// and gates the main light by _MainLightLayerMask.
//
// Vertex colour R seeds the jitter: _DataTex is read at (frac(_Time.y * _Speed), seed-derived V)
// and smoothstepped around 0.5 into a UV shake, a UV zoom (A) and the blink threshold (B).
// _BlinkMode discards where MainTex.a (at the raw UV) < floor(_Cutoff * 4) / 4 (+ jitter) + 0.1.
// _ShadowMode multiplies the colour by that same MainTex.a.
// Light = saturate(main light (or the character light override, or _CustomLightColor) + GI),
// then a fresnel inner glow lerps to _InnerGlowColor, and _EffectTint.a blends towards a
// brightened _EffectTint. Alpha is always 1.
// _CharacterPositionAndHeadHeight / _CharacterHeadDirection / _CharacterHeadPosition /
// _CharacterReceiveShadow / _HalftoneClip / _CustomLightDirection / _EffectAlphaValue are
// declared by the original but read by none of its programs.
//
// NOT-IMPLEMENTED: FOG_LINEAR (client height/dim fog off _Global_Fog* globals only the game sets).
Shader "MMN/FX/FX_Monster_GiantTree"
{
    Properties
    {
        _MainTex ("MainTex", 2D) = "white" {}
        _DataTex ("DataTex", 2D) = "black" {}
        [Toggle] _BlinkMode ("Use Blink", Float) = 0
        [Toggle] _ShadowMode ("Use Shadow", Float) = 0
        _Cutoff ("Blink Animation", Range(0, 1)) = 0
        [Header(Jitter Options)] [Space(10)] [Toggle] _Jittering ("Use Jittering", Float) = 0
        _JitterStrength ("Jitter Strength", Range(0, 1)) = 0.119
        _RandomSeed ("Jitter Random Seed", Range(0, 1)) = 0.254
        _Speed ("Jitter Speed", Range(0, 1)) = 0.1
        _CharacterPositionAndHeadHeight ("xyz: position, w: head height", Vector) = (0,0,0,0)
        _CharacterHeadDirection ("xyz: direction, w: reserved", Vector) = (0,0,1,1)
        _CharacterHeadPosition ("xyz: head world position, w: reserved", Vector) = (0,0,0,0)
        _CharacterReceiveShadow ("x: top, y: bottom", Vector) = (0,0,0,0)
        _HalftoneClip ("_HalftoneClip", Float) = 0
        _CustomLightMode ("_CustomLightMode", Float) = 0
        _CustomLightDirection ("_CustomLightDirection", Vector) = (0,0,-1,0)
        _CustomLightColor ("_CustomLightColor", Color) = (1,1,1,1)
        _CustomGIColor ("_CustomGIColor", Color) = (0.768,0.827,0.854,1)
        _EffectTint ("_EffectTint", Color) = (0,0,0,0)
        _InnerGlow ("_InnerGlow", Float) = 0
        _InnerGlowPower ("_InnerGlowPower", Float) = 0
        _InnerGlowColor ("_InnerGlowColor", Color) = (0,0,0,0)
        _EffectAlphaValue ("_EffectAlphaValue", Float) = 1
    }

    HLSLINCLUDE
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
    #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/LightCookie/LightCookie.hlsl"

    // Client globals: area GI scale and the character light / GI overrides (w = weight).
    // Unset outside the real game, which leaves the plain main light colour.
    float4 _Global_GILightMulti;
    float4 _Global_Character_Light_Color;
    float4 _Global_Character_GI_Color;

    TEXTURE2D(_MainTex); SAMPLER(sampler_MainTex);
    TEXTURE2D(_DataTex); SAMPLER(sampler_DataTex);

    CBUFFER_START(UnityPerMaterial)
        float4 _MainTex_ST;
        float4 _CharacterPositionAndHeadHeight;
        float4 _CharacterHeadDirection;
        float4 _CharacterHeadPosition;
        float4 _CharacterReceiveShadow;
        float4 _CustomLightDirection;
        half4 _CustomLightColor;
        half4 _CustomGIColor;
        half4 _EffectTint;
        half4 _InnerGlowColor;
        half _BlinkMode;
        half _ShadowMode;
        half _Cutoff;
        half _Jittering;
        half _JitterStrength;
        float _RandomSeed;
        float _Speed;
        half _HalftoneClip;
        half _CustomLightMode;
        half _InnerGlow;
        half _InnerGlowPower;
        half _EffectAlphaValue;
    CBUFFER_END

    struct Attributes
    {
        float4 color : COLOR;
        float4 positionOS : POSITION;
        float2 uv : TEXCOORD0;
        float3 normalOS : NORMAL;
    };

    struct Varyings
    {
        float4 color : COLOR;
        float4 positionCS : SV_POSITION;
        float4 uv : TEXCOORD0;      // xy = MainTex UV, zw = raw UV
        float3 viewDirWS : TEXCOORD1;
        float3 normalWS : TEXCOORD2;
        float3 positionWS : TEXCOORD3;
    };

    Varyings vert(Attributes v)
    {
        Varyings o = (Varyings)0;
        float3 positionWS = TransformObjectToWorld(v.positionOS.xyz);
        o.positionCS = TransformWorldToHClip(positionWS);
        o.uv = float4(v.uv * _MainTex_ST.xy + _MainTex_ST.zw, v.uv);
        o.viewDirWS = GetWorldSpaceViewDir(positionWS);
        o.normalWS = TransformObjectToWorldNormal(v.normalOS);
        o.positionWS = positionWS;
        o.color = v.color;
        return o;
    }

    half4 frag(Varyings i) : SV_Target
    {
        float seed = frac(saturate(i.color.r) + _RandomSeed);
        float dataU = frac(_Time.y * _Speed);
        half3 data;
        data.x = SAMPLE_TEXTURE2D(_DataTex, sampler_DataTex, float2(dataU, frac(seed * 0.5 + 0.5))).r;
        data.y = SAMPLE_TEXTURE2D(_DataTex, sampler_DataTex, float2(dataU, frac(seed * 0.5))).r;
        half2 dataBA = SAMPLE_TEXTURE2D(_DataTex, sampler_DataTex, float2(dataU, seed)).ba;
        data.z = dataBA.x;
        data = smoothstep(0.45h, 0.55h, data);

        half blinkStep = floor(_Cutoff * 4.0h) * 0.25h;
        half blinkThreshold = blinkStep + _Jittering * (saturate(blinkStep - data.z + 1.0h) - blinkStep) + 0.1h;
        half shadeAlpha = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, i.uv.zw).a;
        clip(shadeAlpha - _BlinkMode * blinkThreshold);

        float2 shake = (data.xy * 2.0 - 1.0) * _JitterStrength * float2(2.0 * _Jittering, _Jittering);
        float2 shakeUV = i.uv.xy + shake;
        half3 shakeColor = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, shakeUV).rgb;
        float zoom = dataBA.y * 2.0 + 0.6;
        float2 zoomUV = lerp(i.uv.xy, (shakeUV - 0.5) * zoom + 0.5, _Jittering);
        half3 zoomColor = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, zoomUV).rgb;
        half zoomMix = SAMPLE_TEXTURE2D(_DataTex, sampler_DataTex, zoomUV).g;
        half3 color = lerp(shakeColor, zoomColor, zoomMix);
        color = lerp(color, color * shadeAlpha, _ShadowMode);

        half3 mainLightColor = _MainLightColor.rgb;
        #if defined(_LIGHT_COOKIES)
            mainLightColor *= SampleMainLightCookie(i.positionWS);
        #endif
        half3 lightColor = lerp(mainLightColor, _Global_Character_Light_Color.rgb, _Global_Character_Light_Color.w);
        lightColor = _CustomLightMode >= 1.0h ? _CustomLightColor.rgb : lightColor;
        lightColor = ((_MainLightLayerMask & asuint(unity_RenderingLayer.x)) & 0xFFu) != 0u ? lightColor : 0.0h;
        half3 giColor = lerp(_Global_GILightMulti.rgb, _Global_Character_GI_Color.rgb, _Global_Character_GI_Color.w);
        giColor = _CustomLightMode >= 0.5h ? _CustomGIColor.rgb : giColor;
        color *= saturate(lightColor + giColor);

        half ndotv = saturate(dot(SafeNormalize(i.normalWS), SafeNormalize(i.viewDirWS)));
        half glow = saturate(min(pow(1.0h - ndotv, _InnerGlowPower), 1.0h) * _InnerGlow);
        color = lerp(color, _InnerGlowColor.rgb, glow);

        half3 tinted = _EffectTint.rgb * min(color * 20.0h + 0.3h, 1.0h);
        color = lerp(color, tinted, min(_EffectTint.a, 1.0h));
        return half4(color, 1.0h);
    }
    ENDHLSL

    SubShader
    {
        LOD 300
        Tags
        {
            "Queue" = "Geometry"
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
        }

        Pass
        {
            Name "Unlit"
            Tags { "LightMode" = "UniversalForward" }
            Blend One Zero
            BlendOp Add
            ZWrite On
            ZTest LEqual
            Cull Back

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fragment _ _LIGHT_COOKIES
            ENDHLSL
        }
    }

    SubShader
    {
        LOD 100
        Tags
        {
            "Queue" = "Geometry"
            "RenderType" = "Opaque"
            "RenderPipeline" = "UniversalPipeline"
        }

        Pass
        {
            Name "Unlit"
            Blend One Zero
            BlendOp Add
            ZWrite On
            ZTest LEqual
            Cull Back

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_fragment _ _LIGHT_COOKIES
            ENDHLSL
        }
    }
    FallBack Off
}
