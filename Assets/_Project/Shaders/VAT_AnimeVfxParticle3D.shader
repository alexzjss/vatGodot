Shader "VAT/Anime VFX Particle 3D"
{
    Properties
    {
        [MainTexture] _BaseMap("Particle Texture (RGBA)", 2D) = "white" {}
        [MainColor] [HDR] _BaseColor("Particle Color", Color) = (1, 0.66, 0.24, 0.8)
        [HDR] _CoreColor("Core / Light Tint", Color) = (1, 0.93, 0.77, 1)
        _CoreStrength("Core Glow", Range(0, 8)) = 1
        [Enum(Spark,0,Ember,1,Crystal,2,Leaf,3,Smoke,4,Mesh,5)] _Shape("Particle Shape", Float) = 0
        _NoiseScale("Smoke Detail", Range(1, 16)) = 5
        _DepthFade("Soft Intersection (World Units)", Range(0, 2)) = 0.15
        [Enum(Additive,1,Alpha,10)] _DstBlend("Blend Mode", Float) = 10
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }

        Pass
        {
            Name "Particle"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One [_DstBlend], One OneMinusSrcAlpha
            Cull Off
            ZWrite Off

            HLSLPROGRAM
            #pragma vertex VfxVertex
            #pragma fragment VfxFragment
            #pragma multi_compile_instancing
            #include "VAT_AnimeVfx3DCommon.hlsl"

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                half4 _BaseColor, _CoreColor;
                float _CoreStrength, _Shape, _NoiseScale, _DepthFade, _DstBlend;
            CBUFFER_END

            half4 VfxFragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                float2 p = input.uv * 2.0 - 1.0;
                float radius = length(p);
                float light = 1.0 - smoothstep(0.0, 0.65, radius);
                float mask;
                if (_Shape < 0.5)
                {
                    float2 a = abs(p);
                    float crossShape = min(a.x * 4.0 + a.y, a.y * 4.0 + a.x);
                    mask = 1.0 - smoothstep(0.67, 1.0, crossShape);
                }
                else if (_Shape < 1.5)
                {
                    mask = 1.0 - smoothstep(0.2, 0.9, length(p * float2(1.6, 0.95)));
                }
                else if (_Shape < 2.5)
                {
                    float diamond = abs(p.x) * 1.65 + abs(p.y);
                    mask = 1.0 - smoothstep(0.86, 1.0, diamond);
                    light *= p.x < 0.0 ? 0.35 : 1.0;
                }
                else if (_Shape < 3.5)
                {
                    float leaf = abs(p.x - 0.22 * (1.0 - p.y * p.y)) * 2.1 + p.y * p.y;
                    mask = 1.0 - smoothstep(0.83, 1.0, leaf);
                    light *= 0.45 + 0.55 * smoothstep(0.12, 0.24, abs(p.x));
                }
                else if (_Shape < 4.5)
                {
                    float drift = _Time.y * 0.4;
                    float wisps = VfxNoise(p * _NoiseScale + float2(drift, -drift * 1.4));
                    mask = (1.0 - smoothstep(0.3, 1.0, radius)) * smoothstep(0.12, 0.82, wisps);
                    light = wisps * saturate(0.5 + p.y * 0.5);
                }
                else
                {
                    mask = 1.0;
                    light = 0.2 + 0.8 * VfxFacing(input);
                }
                half4 tex = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, TRANSFORM_TEX(input.uv, _BaseMap));
                half alpha = saturate(mask * tex.a * _BaseColor.a * input.color.a * VfxDepthFade(input, _DepthFade));
                half3 color = tex.rgb * (_BaseColor.rgb + _CoreColor.rgb * _CoreStrength * light) * input.color.rgb;
                return half4(color * alpha, alpha);
            }
            ENDHLSL
        }
    }
}
