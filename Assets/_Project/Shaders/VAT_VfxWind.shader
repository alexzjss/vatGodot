Shader "VAT/VFX/Wind"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (0.48,0.91,0.82,0.65)
        [HDR] _CoreColor("Highlight Color", Color) = (1.2,1.55,1.4,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        [Toggle] _VertexTint("Use Vertex Tint", Float) = 0
        _Speed("Flow Speed", Range(0, 6)) = 1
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
                float t = _Time.y * _Speed * 2.3;
                float stream = uv.x * 8.0 - t;
                float curve = uv.y - 0.5 + 0.19 * sin(uv.x * 3.14159) +
                    (VfxNoise(float2(stream, uv.y * 5.0)) - 0.5) * 0.14;
                float blade = exp(-abs(curve) * 15.0);
                float streak = pow(saturate(0.5 + 0.5 * sin(curve * 94.0 + sin(stream * 1.3))), 8.0);
                streak *= smoothstep(0.28, 0.78, VfxNoise(float2(stream, uv.y * 31.0)));
                float taper = smoothstep(0.0, 0.4, uv.x) * smoothstep(0.0, 0.13, 1.0 - uv.x);
                half3 color = lerp(_BaseColor.rgb, _CoreColor.rgb, saturate(streak + blade * 0.28));
                return VfxPremultiply(color * input.color.rgb,
                    (blade * 0.31 + streak * 0.48) * taper * VfxEdges(uv, 0.12) * input.color.a * _Intensity * _BaseColor.a);
            }
            ENDHLSL
        }
    }
}
