// Recreation of the shipped MMN/FX/FX_MMCustomParticle.
//
// Properties and render states follow the extracted contract
// (Contracts/Original/MMN_FX_FX_MMCustomParticle.contract.json).
// Maths are read from the shader in AssetPackages/Starter/0011.blob chunk 87; its D3D11
// bytecode is dumped into _re_work/shader_contracts/MMN_FX_FX_MMCustomParticle.asm.txt.
//
// A whole particle system in the vertex stage. The mesh is a stack of quads; vertex colour R
// (+ _RamdomSeed) is hashed into three random numbers per quad.
//   life      frac(_Time.y * _ParticleSpeed + R * _FlowConstant), or frac(_ManualTime + ...)
//   size      lerp(_StartSize, _EndSize, life) + sin(life * _SizeWaveTimeSpeed) * _SizeWave,
//             times _SizeRandom spread, _Scale.xy and the object's X / Y axis lengths
//   rotation  _RotationSpeed * _Time.y + _Rotation, fed to sincos as is (radians)
//   position  spawn point in +-_EmitterDimention, spun by the orbital speeds * life * 2pi,
//             plus (direction * velocity + (wind + gravity) * life^2) * life
//   flipbook  frame from life (_MatchParticleLife) or from _Time.y * _FlipbookSpeed
//   alpha     min(life^_StartAlpha * (1 - life)^_EndAlpha, 1), colour lerps on life^0.45
// _LightReceive tints in the vertex stage. The fragment always fades against scene depth
// (saturate(sceneEyeDepth - |viewZ|)), on top of the optional soft particle fade.
// _DebugColor outputs the shipped debug interpolator, which the vertex stage leaves at 0.
// The shipped _GLOBAL_OPTION_VERY_LOW variants only reorder instructions; not declared here.
//
// The shipped SubShader is tagged "RenderPipeline" = "UniversalRenderPipeline", which stock
// URP does not match; it is "UniversalPipeline" here so the SubShader is used.
// The shipped pass blends alpha with [_BlendSrc] [_BlendDst], same as colour.
// _Global_Night2Day is a client global. Unset it is 0, which reads as night.
//
// NOT-IMPLEMENTED: FOG_LINEAR (_FogReceive has no effect).
Shader "MMN/FX/FX_MMCustomParticle"
{
    Properties
    {
        _RamdomSeed ("不是高达种子，是随机种子", Float) = 0
        [Toggle] _Billboard ("广告牌开启", Float) = 1
        _EmitterDimention ("发射器尺寸", Vector) = (0.1,0.1,0.1,1)
        _FlowConstant ("流动常数（0为Burst）", Range(0, 1)) = 1
        _StartSize ("粒子起始大小", Float) = 0.5
        _EndSize ("粒子结束大小", Float) = 0.5
        _SizeRandom ("粒子大小随机", Range(0, 1)) = 0
        _Scale ("粒子缩放", Vector) = (1,1,1,1)
        _SizeWave ("粒子大小波动", Range(0, 1)) = 0
        _SizeWaveTimeSpeed ("粒子大小波动速度", Float) = 30
        _ParticleSpeed ("粒子速度", Float) = 0.3
        _ParticleSpread ("粒子扩散角度", Range(0, 360)) = 60
        _ParticleVelocityStart ("起始速度", Float) = 3
        _ParticleVelocityEnd ("结束速度", Float) = 3
        _ParticleDirection ("粒子方向", Vector) = (0,1,0,0)
        _OrbitalSpeedMin ("Orbital Min (xyz)", Vector) = (0,0,0,0)
        _OrbitalSpeedMax ("Orbital Max (xyz)", Vector) = (0,0,0,0)
        _Wind ("风", Vector) = (0,0,0,0)
        _Gravity ("重力", Vector) = (0,0,0,0)
        [Toggle] _IfRandomRotation ("旋转方向随机？", Float) = 0
        [Toggle] _IfRandomRotationStart ("起始旋转角度随机？", Float) = 0
        _RotationSpeed ("旋转速度", Float) = 0
        _Rotation ("初始旋转角度", Float) = 0
        _BaseMap ("基础贴图", 2D) = "white" {}
        _Flipbook ("序列帧 XY", Vector) = (1,1,0,0)
        _FlipbookSpeed ("序列帧速度", Float) = 1
        [Toggle] _MatchParticleLife ("与粒子生命周期匹配？", Float) = 0
        _StartColor ("粒子起始颜色", Color) = (1,1,1,1)
        _EndColor ("粒子结束颜色", Color) = (1,1,1,1)
        _StartAlpha ("粒子起始透明度", Range(0.1, 10)) = 0.1
        _EndAlpha ("粒子结束透明度", Range(0.1, 10)) = 0.1
        [Toggle(_DISSOLVE_FEATURE)] _IsDissolve ("开启溶解", Float) = 0
        _DissolveMap ("溶解贴图", 2D) = "gray" {}
        _DissolveAmount ("溶解进度", Range(0, 1)) = 1
        [Toggle] _DissolveCutoff ("开启溶解裁剪？", Float) = 1
        _DissolveEdgeColor ("溶解边缘颜色", Color) = (0,0,0,0)
        _DissolveEdgeWidth ("溶解边缘宽度", Range(0, 1)) = 0.5
        [KeywordEnum(Default, OnlyDay, OnlyNight)] _Day_Alpha ("昼夜可见性", Float) = 0
        [Toggle] _IsDebugTime ("使用手动时间", Float) = 0
        _ManualTime ("手动时间控制", Range(0, 1)) = 0
        [Toggle] _DebugColor ("使用调试颜色", Float) = 0
        [Toggle] _LightReceive ("接收光照？", Float) = 0
        _LightRatio ("lightRatio", Range(0, 1)) = 1
        [Toggle] _FogReceive ("接收雾效？", Float) = 0
        [ToggleUI] _NearPlaneAlpha ("NearPlaneAlpha", Range(0, 18)) = 0
        _NearPlaneAlphaEdge ("NearPlaneAlphaEdge", Vector) = (0.1,1,2,4)
        [ToggleUI] _NearPlaneInvertDistance ("NearPlaneInvertDistance", Range(0, 1)) = 0
        [ToggleUI] _NearPlaneDitherMode ("NearPlaneDither", Range(0, 1)) = 0
        [ToggleUI] _NearPlaneDirectionMode ("NearPlaneDirectionMode", Range(0, 1)) = 0
        _NearPlaneDirectionValue ("NearPlaneDirectionValue", Vector) = (0,0.5,0,0)
        [ToggleUI] _SoftParticle ("SoftParticle", Range(0, 1)) = 0
        _SoftParticleNearFadeDistance ("Soft Particle Near Fade", Float) = 0
        _SoftParticleFarFadeDistance ("Soft Particle Far Fade", Float) = 1
        _SoftParticleFadeOutRange ("SoftParticleFadeOutRange", Range(0, 10)) = 1
        [Toggle(_RAYCAST_ON)] _Raycast ("Raycast", Float) = 1
        _RaycastHarftoneClip ("RaycastHarftoneClip", Range(0, 1)) = 0
        _RaycastMinimumAlpha ("RaycastMinimumAlpha", Range(0, 1)) = 0
        _TransitionValue ("TransitionValue", Float) = 1
        _SpawnTransition ("SpawnTransition", Range(0, 1)) = 0
        _BlendMode ("Blend Mode", Float) = -1
        [Enum(UnityEngine.Rendering.CullMode)] _CullMode ("Cull Mode", Float) = 0
        [Enum(UnityEngine.Rendering.CompareFunction)] _ZTest ("Z Test", Float) = 0
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendSrc ("Blend Src", Float) = 5
        [Enum(UnityEngine.Rendering.BlendMode)] _BlendDst ("Blend Dst", Float) = 10
    }

    SubShader
    {
        Tags
        {
            "Queue" = "Transparent"
            "RenderType" = "Transparent"
            "RenderPipeline" = "UniversalPipeline"
            "PreviewType" = "Plane"
        }

        Pass
        {
            // Unnamed and without a LightMode tag in the shipped shader, so URP draws it as
            // SRPDefaultUnlit.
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
            #pragma shader_feature_local_fragment _DISSOLVE_FEATURE

            #define MMN_FX_USE_DEPTH

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
            #include "../Include/MMN_FX_Common.hlsl"

            TEXTURE2D(_BaseMap); SAMPLER(sampler_BaseMap);
            TEXTURE2D(_DissolveMap); SAMPLER(sampler_DissolveMap);

            float _Global_Night2Day;

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                float4 _DissolveMap_ST;
                float4 _EmitterDimention;
                float4 _Scale;
                float4 _ParticleDirection;
                float4 _OrbitalSpeedMin;
                float4 _OrbitalSpeedMax;
                float4 _Wind;
                float4 _Gravity;
                float4 _Flipbook;
                half4 _StartColor;
                half4 _EndColor;
                half4 _DissolveEdgeColor;
                float4 _NearPlaneAlphaEdge;
                float4 _NearPlaneDirectionValue;
                float _RamdomSeed;
                float _Billboard;
                float _FlowConstant;
                float _StartSize;
                float _EndSize;
                float _SizeRandom;
                float _SizeWave;
                float _SizeWaveTimeSpeed;
                float _ParticleSpeed;
                float _ParticleSpread;
                float _ParticleVelocityStart;
                float _ParticleVelocityEnd;
                float _IfRandomRotation;
                float _IfRandomRotationStart;
                float _RotationSpeed;
                float _Rotation;
                float _FlipbookSpeed;
                float _MatchParticleLife;
                float _StartAlpha;
                float _EndAlpha;
                half _IsDissolve;
                half _DissolveAmount;
                half _DissolveCutoff;
                half _DissolveEdgeWidth;
                half _Day_Alpha;
                float _IsDebugTime;
                float _ManualTime;
                half _DebugColor;
                half _LightReceive;
                half _LightRatio;
                half _FogReceive;
                half _NearPlaneAlpha;
                half _NearPlaneInvertDistance;
                half _NearPlaneDitherMode;
                half _NearPlaneDirectionMode;
                half _SoftParticle;
                float _SoftParticleNearFadeDistance;
                float _SoftParticleFarFadeDistance;
                half _SoftParticleFadeOutRange;
                half _Raycast;
                half _RaycastHarftoneClip;
                half _RaycastMinimumAlpha;
                half _TransitionValue;
                half _SpawnTransition;
                half _BlendMode;
                half _CullMode;
                half _ZTest;
                half _BlendSrc;
                half _BlendDst;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float4 color : COLOR;
                float2 uv0 : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float life : COLOR;
                float4 uv : TEXCOORD0;          // xy flipbook UV, w alpha over life
                float4 screenPos : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                half4 color : TEXCOORD3;
            };

            // The shipped integer mix: one seed in, three 32 bit hashes out.
            float3 ParticleHashBits(float seed)
            {
                uint n = (uint)(int)round(seed * 255.0);
                uint a = n ^ 0x41c64e6du;
                uint b = (n + a) ^ n;
                uint c = (b * 0x08088405u) ^ a;
                uint d = c + n;
                uint e = d ^ a;
                uint f = b * 0x08088405u + e;
                uint h = (f * d + a) * 0x27d4eb2du;
                uint i = (h << 3) ^ d;
                uint j = (i << 3) + f;
                return float3(h, j, i);
            }

            float2 Rotate2D(float2 p, float angle)
            {
                float s, c;
                sincos(angle, s, c);
                return mul(float2x2(c, -s, s, c), p);
            }

            Varyings vert(Attributes v)
            {
                Varyings o = (Varyings)0;

                float3 bits = ParticleHashBits(v.color.r + _RamdomSeed);
                float3 rnd = bits * 2.3283064365386963e-10;                // [0, 1)
                float3 rndSigned = bits * 4.6566128730773926e-10 - 1.0;    // [-1, 1)
                float rndAvg = (rnd.x + rnd.y + rnd.z) / 3.0;

                float2 quad = v.positionOS.xy * _Scale.xy;
                quad *= _SizeRandom * ((rndAvg * 2.0 - 1.0) * 3.0 - 1.0) + 1.0;

                float rotation = _RotationSpeed * _Time.y + _Rotation;
                rotation = _IfRandomRotationStart == 1.0 ? rndSigned.y * 180.0 + rotation : rotation;
                rotation = _IfRandomRotation == 1.0 ? sign(rndSigned.x) * rotation : rotation;
                quad = Rotate2D(quad, rotation);
                quad *= float2(length(UNITY_MATRIX_M._m00_m10_m20), length(UNITY_MATRIX_M._m01_m11_m21));

                bool manualTime = _IsDebugTime == 1.0;
                float life = frac((manualTime ? _ManualTime : _Time.y)
                                  * (manualTime ? 1.0 : _ParticleSpeed)
                                  + v.color.r * _FlowConstant);

                quad *= lerp(_StartSize, _EndSize, life) + sin(life * _SizeWaveTimeSpeed) * _SizeWave;

                // Camera facing: right is mirrored, the quad's own Z runs along the camera's
                // backward axis.
                float3 objectPosWS = UNITY_MATRIX_M._m03_m13_m23;
                float3 billboardWS = mul((float3x3)UNITY_MATRIX_I_V, float3(-quad.x, quad.y, v.positionOS.z))
                                   + objectPosWS;
                float3 localPos = _Billboard == 1.0
                    ? TransformWorldToObject(billboardWS)
                    : float3(quad, v.positionOS.z);

                // Spawn point, spun about X, then Y, then Z.
                float3 orbit = lerp(_OrbitalSpeedMin.xyz, _OrbitalSpeedMax.xyz, rnd) * (life * 6.28318);
                float3 spawn = rndSigned * _EmitterDimention.xyz;
                spawn.yz = Rotate2D(spawn.yz, orbit.x);
                spawn.zx = Rotate2D(spawn.zx, orbit.y);
                spawn.xy = Rotate2D(spawn.xy, orbit.z);

                float3 direction = normalize(normalize(_ParticleDirection.xyz)
                                             + rndSigned * ((_ParticleSpread + 1e-5) / 180.0));
                float3 forceOS = TransformWorldToObject(_Wind.xyz + _Gravity.xyz + objectPosWS);
                float velocity = lerp(_ParticleVelocityStart, _ParticleVelocityEnd, life);
                float3 positionOS = localPos + spawn
                                  + (direction * velocity + forceOS * (life * life)) * life;

                o.positionWS = TransformObjectToWorld(positionOS);
                o.positionCS = TransformWorldToHClip(o.positionWS);
                o.screenPos = ComputeScreenPos(o.positionCS);
                o.life = life;

                float frameCount = _Flipbook.x * _Flipbook.y;
                float frame = _MatchParticleLife == 1.0
                    ? life * frameCount
                    : (frac(_Time.y * _FlipbookSpeed) + rndAvg) * (frameCount - 1.0);
                float index = floor(fmod(frame + 1e-5, frameCount));
                float2 tile = 1.0 / _Flipbook.xy;
                float row = floor((index + 0.5) * tile.x);
                float column = index - _Flipbook.x * row;
                o.uv.xy = (float2(column, _Flipbook.y - (row + 1.0)) + v.uv0) * tile;
                o.uv.w = min(pow(life, _StartAlpha) * pow(1.0 - life, _EndAlpha), 1.0);

                float3 light = _LightReceive == 1.0
                    ? _LightRatio * (saturate(_MainLightColor.rgb + _Global_GILightMulti.rgb) - 1.0) + 1.0
                    : 1.0;
                o.color = lerp(_StartColor, _EndColor, pow(life, 0.45)) * float4(light, 1.0);
                return o;
            }

            half4 frag(Varyings i) : SV_Target
            {
                if (_DebugColor == 1.0)
                    return half4(0.0h, 0.0h, 0.0h, 1.0h);

                half4 tex = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.uv.xy);
                half3 color = tex.rgb * i.color.rgb;

                #if defined(_DISSOLVE_FEATURE)
                    half dissolve = SAMPLE_TEXTURE2D(_DissolveMap, sampler_DissolveMap,
                        i.uv.xy * _DissolveMap_ST.xy + _DissolveMap_ST.zw).r;
                    half threshold = saturate((half)i.life * _DissolveAmount);
                    half edge = saturate(1.0h - abs(dissolve - threshold) / _DissolveEdgeWidth)
                              * _DissolveEdgeColor.a;
                    color = lerp(color, _DissolveEdgeColor.rgb, edge);
                #endif

                float2 screenUV = i.screenPos.xy / i.screenPos.w;
                float sceneEye = LinearEyeDepth(SampleSceneDepth(screenUV), _ZBufferParams);
                float viewZ = mul(UNITY_MATRIX_V, float4(i.positionWS, 1.0)).z;
                half alpha = tex.a * saturate(saturate(sceneEye - abs(viewZ)) * (i.uv.w * i.color.a));

                #if defined(_DISSOLVE_FEATURE)
                    alpha *= _DissolveCutoff == 1.0
                        ? step(threshold, dissolve)
                        : smoothstep(threshold - _DissolveEdgeWidth, threshold + _DissolveEdgeWidth, dissolve);
                #endif

                // _Day_Alpha 0 always, 1 fades in with daylight, 2 fades out with it.
                half daylight = saturate((half)_Global_Night2Day);
                half dayNight = lerp(1.0h, daylight, saturate(_Day_Alpha));
                dayNight = saturate(saturate(_Day_Alpha - 1.0h) * (1.0h - 2.0h * dayNight) + dayNight);
                alpha = saturate(alpha * dayNight);

                alpha *= MMN_NearPlaneFade(i.positionWS, i.screenPos, _NearPlaneAlpha,
                                           _NearPlaneAlphaEdge, _NearPlaneInvertDistance,
                                           _NearPlaneDirectionMode, _NearPlaneDirectionValue,
                                           _RaycastMinimumAlpha, _NearPlaneDitherMode);
                #ifdef _RAYCAST_ON
                    alpha *= saturate(max(1.0h - _RaycastHarftoneClip, _RaycastMinimumAlpha));
                #endif

                alpha *= MMN_SoftParticleFade(i.screenPos, _SoftParticle,
                                              _SoftParticleNearFadeDistance,
                                              _SoftParticleFarFadeDistance,
                                              _SoftParticleFadeOutRange);

                MMN_ApplyModeTransition(color, alpha, _BlendMode, _TransitionValue, _SpawnTransition);
                return half4(color, alpha);
            }
            ENDHLSL
        }
    }
    FallBack Off
}
