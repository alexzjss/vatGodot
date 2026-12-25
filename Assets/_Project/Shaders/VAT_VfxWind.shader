Shader "VAT/VFX/Wind"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (0.48,0.91,0.82,0.65)
        [HDR] _CoreColor("Highlight Color", Color) = (1.2,1.55,1.4,1)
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
            Name "Wind"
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
                float t = _Time.y * _Speed * 2.3;
                float stream = uv.x * 8.0 - t;
                float curve = uv.y - 0.5 + 0.19 * sin(uv.x * 3.14159) +
                    (VfxNoise(float2(stream, uv.y * 5.0)) - 0.5) * 0.14;
                float fiber = VfxFbm(float2(stream * 0.65, curve * 23.0));
                float edge = abs(curve) + (fiber - 0.48) * 0.18;
                float ink = (1.0 - smoothstep(0.13, 0.25, edge)) * smoothstep(0.18, 0.65, fiber);
                float body = 1.0 - smoothstep(0.046, 0.13, abs(curve));
                float crest = 1.0 - smoothstep(0.012, 0.040, abs(curve + 0.038));
                crest *= smoothstep(0.28, 0.7, VfxNoise(float2(stream, curve * 36.0)));
                float taper = smoothstep(0.0, 0.38, uv.x) * smoothstep(0.0, 0.13, 1.0 - uv.x);
                float coverage = taper * VfxEdges(uv, 0.11) * input.color.a * _Intensity;
                half3 color = lerp(_BaseColor.rgb * lerp(0.53, 1.25, body), _CoreColor.rgb, crest);
                half4 ribbon = VfxPremultiply(color * input.color.rgb,
                    (ink * 0.29 + body * 0.37 + crest * 0.34) * coverage * _BaseColor.a);
                float sparks = VfxSpark(float2(uv.x * 24.0 - t * 7.0, uv.y * 18.0), t, 0.86, 1.75);
                sparks *= (1.0 - smoothstep(0.12, 0.43, abs(curve))) * VfxSoftDepth(input, _SoftDepthDistance);
                ribbon.rgb += _CoreColor.rgb * _CoreColor.a * input.color.rgb * sparks * coverage * 0.64;
                return ribbon;
            }
            ENDHLSL
        }
    }
}
