Shader "VAT/VFX/Fire"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (1.8,0.21,0.035,1)
        [HDR] _CoreColor("Highlight Color", Color) = (3.1,2.4,1.35,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        [Toggle] _VertexTint("Use Vertex Tint", Float) = 0
        _Speed("Flow Speed", Range(0, 6)) = 1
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
                float2 p = uv * float2(5.0, 4.0) - float2(0, t * 1.8);
                float flow = VfxFbm(p + float2(VfxNoise(p + 13.1), 0));
                float width = lerp(0.43, 0.07, uv.y);
                float drift = (VfxNoise(float2(uv.y * 4.0, t * 1.3)) - 0.5) * uv.y * 0.31;
                float field = 1.0 - abs(uv.x - 0.5 - drift) / width - uv.y * 0.88 + (flow - 0.5) * 1.25;
                float flame = smoothstep(-0.19, 0.22, field);
                float heat = smoothstep(0.25, 1.05, field) * (1.0 - uv.y * 0.65);
                float2 embersUV = uv * float2(19, 14) - float2(drift * 11, t * 6);
                float2 emberCell = floor(embersUV);
                float2 emberPoint = lerp(0.22, 0.78, float2(VfxHash(emberCell), VfxHash(emberCell + 11.6)));
                float ember = (1.0 - smoothstep(0.045, 0.19, length(frac(embersUV) - emberPoint))) *
                    step(0.84, VfxHash(emberCell + 19.8)) * smoothstep(0.25, 0.8, uv.y);
                half3 color = lerp(_BaseColor.rgb * lerp(0.43, 1.3, flow), _CoreColor.rgb, heat);
                return VfxPremultiply(lerp(color, _CoreColor.rgb, ember) * input.color.rgb,
                    max(flame * _BaseColor.a, ember * _CoreColor.a) * VfxEdges(uv, 0.10) * input.color.a * _Intensity);
            }
            ENDHLSL
        }
    }
}
