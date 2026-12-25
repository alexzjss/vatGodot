Shader "VAT/VFX/Poison"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (0.28,0.51,0.11,0.75)
        [HDR] _CoreColor("Highlight Color", Color) = (0.85,1.45,0.27,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        [Toggle] _VertexTint("Use Vertex Tint", Float) = 0
        _Speed("Flow Speed", Range(0, 6)) = 1
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }
        Pass
        {
            Name "Poison"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One OneMinusSrcAlpha, One OneMinusSrcAlpha
            Cull Off
            ZWrite Off

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex VfxVertex
            #pragma fragment Fragment
            #pragma multi_compile_instancing
            #include "VAT_VfxCommon.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor, _CoreColor;
                float _Intensity, _Speed, _VertexTint;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                input.color = lerp(half4(1, 1, 1, 1), input.color, _VertexTint);
                float2 uv = input.uv;
                float t = _Time.y * _Speed;
                float2 p = uv * float2(7, 8) - float2(0.3, 1.15) * t;
                float haze = VfxFbm(p * 0.59 + (VfxNoise(p * 0.27) - 0.5) * 1.6);
                p += (haze - 0.5) * 0.8;
                float radius = 0.24 + 0.10 * sin(t * 4.0 + VfxHash(floor(p)) * 6.283);
                float d = length(frac(p) - 0.5);
                float rings = 1.0 - smoothstep(0.02, 0.09, abs(d - radius));
                float caustic = pow(saturate(1.0 - abs(VfxNoise(p * 1.8) - haze) * 5.5), 6.0);
                float field = 1.0 - length((uv - 0.5) * float2(1.85, 2.1)) + (haze - 0.5) * 0.6;
                float rim = exp(-abs(field - 0.11) * 10.0);
                half3 color = lerp(_BaseColor.rgb * (0.48 + haze * 0.72), _CoreColor.rgb,
                    saturate((rim * 0.48 + rings * 0.43 + caustic * 0.24) * _CoreColor.a));
                return VfxPremultiply(color * input.color.rgb,
                    smoothstep(-0.03, 0.55, field) * (0.37 + haze * 0.47 + rings * 0.16) *
                    VfxEdges(uv, 0.13) * input.color.a * _Intensity * _BaseColor.a);
            }
            ENDHLSL
        }
    }
}
