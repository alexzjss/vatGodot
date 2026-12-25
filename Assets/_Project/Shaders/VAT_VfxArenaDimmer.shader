Shader "VAT/VFX/Arena Dimmer"
{
    Properties
    {
        _TintColor("Tint", Color) = (0.018,0.026,0.064,1)
        _DimIntensity("Dim Intensity", Range(0,1)) = 0
        _Vignette("Vignette Strength", Range(0,1)) = 0.72
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Overlay" }
        Pass
        {
            Name "ArenaDimmer"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One OneMinusSrcAlpha, One OneMinusSrcAlpha
            Cull Off
            ZWrite Off
            ZTest Always

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex VfxVertex
            #pragma fragment Fragment
            #pragma multi_compile_instancing
            #include "VAT_VfxCommon.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _TintColor;
                float _DimIntensity, _Vignette;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                float2 centered = (input.uv - 0.5) * 2.0;
                float radial = smoothstep(0.19, 1.21, length(centered));
                return VfxPremultiply(_TintColor.rgb,
                    _DimIntensity * _TintColor.a * lerp(0.29, 0.29 + 0.6 * _Vignette, radial));
            }
            ENDHLSL
        }
    }
}
