Shader "VAT/VFX/Fire"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (1.8,0.21,0.035,1)
        [HDR] _CoreColor("Highlight Color", Color) = (3.1,2.4,1.35,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        [Toggle] _VertexTint("Use Vertex Tint", Float) = 0
        _Speed("Flow Speed", Range(0, 6)) = 1
        _SoftDepthDistance("Soft Spark Intersection (World Units)", Range(0, 1)) = 0.2
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }
        Pass
        {
            Name "Fire"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One OneMinusSrcAlpha, One OneMinusSrcAlpha
            Cull Off
            ZWrite Off

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex VfxVertex
            #pragma fragment Fragment
            #pragma multi_compile_instancing
            #define VAT_VFX_SOFT_DEPTH 1
            #include "VAT_VfxCommon.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor, _CoreColor;
                float _Intensity, _Speed, _VertexTint, _SoftDepthDistance;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                input.color = lerp(half4(1, 1, 1, 1), input.color, _VertexTint);
                float2 uv = input.uv;
                float t = _Time.y * _Speed;
                float2 p = uv * float2(5.0, 4.0) - float2(0, t * 1.8);
                float flow = VfxFbm(p + float2(VfxNoise(p + 13.1), 0));
                float width = lerp(0.43, 0.07, uv.y);
                float drift = (VfxNoise(float2(uv.y * 4.0, t * 1.3)) - 0.5) * uv.y * 0.31;
                float field = 1.0 - abs(uv.x - 0.5 - drift) / width - uv.y * 0.88 + (flow - 0.5) * 1.25;
                float fibers = VfxNoise(p * float2(5.6, 0.74));
                float hem = smoothstep(-0.22, 0.06, field + (fibers - 0.5) * 0.30);
                float body = smoothstep(0.17, 0.33, field + (fibers - 0.5) * 0.18);
                float heat = smoothstep(0.53, 0.69, field) * lerp(1.0, 0.44, uv.y);
                float ember = VfxSpark(uv * float2(23, 16) - float2(drift * 13, t * 8.6), t, 0.77, 0.44);
                ember *= smoothstep(0.17, 0.8, uv.y) * VfxSoftDepth(input, _SoftDepthDistance);
                half3 paint = _BaseColor.rgb * lerp(0.42, 1.40, body);
                paint = lerp(paint, lerp(_CoreColor.rgb, 3.2h, 0.33h), heat);
                float coverage = input.color.a * _Intensity * VfxEdges(uv, 0.10);
                half4 flame = VfxPremultiply(paint * input.color.rgb,
                    hem * lerp(0.58, 1.0, body) * _BaseColor.a * coverage);
                flame.rgb += _CoreColor.rgb * _CoreColor.a * input.color.rgb * ember * coverage;
                return flame;
            }
            ENDHLSL
        }
    }
}
