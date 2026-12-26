Shader "VAT/Anime VFX Ribbon 3D"
{
    Properties
    {
        [MainTexture] _BaseMap("Brush Mask (RGBA)", 2D) = "white" {}
        [MainColor] [HDR] _BaseColor("Paint Color", Color) = (0.25, 0.55, 1, 0.85)
        [HDR] _CoreColor("Core Color", Color) = (1, 0.9, 0.76, 1)
        _CoreStrength("Core Glow", Range(0, 8)) = 2
        _CoreWidth("Core Width", Range(0.01, 1)) = 0.3
        _BrushScale("Brush Grain", Range(1, 64)) = 24
        _EdgeRoughness("Painted Edge Roughness", Range(0, 0.5)) = 0.22
        _Scroll("UV Scroll (XY)", Vector) = (-1.2, 0, 0, 0)
        _ScrollSpeed("UV Scroll Speed Multiplier", Float) = 1
        [HideInInspector] _ScrollOffset("UV Scroll Offset (XY)", Vector) = (0, 0, 0, 0)
        _Dissolve("Dissolve", Range(0, 1)) = 0
        _DepthFade("Soft Intersection (World Units)", Range(0, 2)) = 0.15
        [Enum(Additive,1,Alpha,10)] _DstBlend("Blend Mode", Float) = 10
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }

        Pass
        {
            Name "Ribbon"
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
                float4 _BaseMap_ST, _Scroll, _ScrollOffset;
                half4 _BaseColor, _CoreColor;
                float _CoreStrength, _CoreWidth, _BrushScale, _EdgeRoughness, _ScrollSpeed, _Dissolve, _DepthFade, _DstBlend;
            CBUFFER_END

            half4 VfxFragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                float2 flow = input.uv + _Scroll.xy * (_Time.y * _ScrollSpeed) + _ScrollOffset.xy;
                float grain = VfxNoise(flow * float2(_BrushScale, 5.0));
                float span = abs(input.uv.y * 2.0 - 1.0);
                float edge = span + (grain - 0.5) * _EdgeRoughness;
                float painted = 1.0 - smoothstep(0.84, 1.0 + fwidth(edge), edge);
                float ends = smoothstep(0.0, 0.13, min(input.uv.x, 1.0 - input.uv.x));
                float threshold = grain * 0.88 + 0.08;
                float remaining = smoothstep(_Dissolve, _Dissolve + 0.06, threshold);
                half4 paint = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, TRANSFORM_TEX(flow, _BaseMap));
                half alpha = saturate(painted * ends * remaining * VfxDepthFade(input, _DepthFade)
                                      * paint.a * _BaseColor.a * input.color.a);
                half core = 1.0 - smoothstep(0.0, _CoreWidth, span);
                half3 color = (paint.rgb * _BaseColor.rgb + core * _CoreColor.rgb * _CoreStrength) * input.color.rgb;
                return half4(color * alpha, alpha);
            }
            ENDHLSL
        }
    }
}
