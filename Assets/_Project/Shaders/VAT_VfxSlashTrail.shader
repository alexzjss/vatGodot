Shader "VAT/VFX/Slash Trail"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (0.72,0.82,0.94,0.89)
        [HDR] _CoreColor("Highlight Color", Color) = (1.3,1.15,0.94,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        _Speed("Flow Speed", Range(0, 6)) = 1
        _Paint("Paint Weight", Range(0, 1)) = 0.8
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }
        Pass
        {
            Name "SlashTrail"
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
                float _Intensity, _Speed;
                float _Paint;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                float2 uv = input.uv;
                float grain = VfxFbm(uv * float2(17.0, 7.0) - float2(_Time.y * _Speed * 0.45, 0));
                float fibers = VfxNoise(uv * float2(18.0, 87.0));
                float crossSection = abs(uv.y * 2.0 - 1.0);
                float edge = crossSection + (grain - 0.55) * 0.47 * _Paint;
                float softness = max(fwidth(edge), lerp(0.44, 0.3, _Paint));
                float stroke = 1.0 - smoothstep(0.96 - softness, 0.96, edge);
                float dryBrush = lerp(1.0, lerp(0.43, 1.0, smoothstep(0.23, 0.68, fibers)), _Paint * crossSection);
                float core = exp(-crossSection * lerp(7.5, 14.0, _Paint)) * lerp(0.16, 1.0, _Paint);
                half3 color = _BaseColor.rgb * lerp(0.66, 1.16, grain) +
                    _CoreColor.rgb * _CoreColor.a * core;
                return VfxPremultiply(color * input.color.rgb,
                    stroke * dryBrush * input.color.a * _BaseColor.a * _Intensity);
            }
            ENDHLSL
        }
    }
}
