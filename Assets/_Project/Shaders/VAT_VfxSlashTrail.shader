Shader "VAT/VFX/Slash Trail"
{
    Properties
    {
        [HDR] _BaseColor("Elemental Ink Color", Color) = (0.72,0.82,0.94,0.89)
        [HDR] _CoreColor("Inner Ink Color", Color) = (1.3,1.15,0.94,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        _Speed("Flow Speed", Range(0, 6)) = 1
        _Paint("Paint Weight", Range(0, 1)) = 0.8
        _PanSpeed("Brush UV Pan (XY)", Vector) = (-0.47, 0.08, 0, 0)
        _MaskPanSpeed("Mask UV Pan (XY)", Vector) = (0.31, -0.19, 0, 0)
        _MaskMap("Edge Dissolve Mask", 2D) = "white" {}
        _DissolveAmount("Edge Dissolve", Range(0, 1)) = 0.58
        _DissolveEdge("Dissolve Edge Softness", Range(0.01, 0.4)) = 0.11
        _CoreEmission("White Core Emission", Range(0, 8)) = 2.7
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
            TEXTURE2D(_MaskMap);
            SAMPLER(sampler_MaskMap);

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor, _CoreColor;
                float4 _PanSpeed, _MaskPanSpeed, _MaskMap_ST;
                float _Intensity, _Speed, _Paint, _CoreEmission, _DissolveAmount, _DissolveEdge;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                float2 uv = input.uv;
                float time = _Time.y * _Speed;
                float2 brushUV = uv + _PanSpeed.xy * time;
                float2 maskUV = TRANSFORM_TEX(uv, _MaskMap) + _MaskPanSpeed.xy * time;
                float grain = VfxFbm(brushUV * float2(16.0, 8.0));
                float fibers = VfxNoise(brushUV * float2(14.0, 92.0));
                float crossSection = abs(uv.y * 2.0 - 1.0);
                float edge = crossSection + (grain - 0.5) * 0.39 * _Paint;
                float feather = max(fwidth(edge), lerp(0.35, 0.13, _Paint));
                float stroke = 1.0 - smoothstep(0.99 - feather, 0.99, edge);
                float dissolve = 1.0;
                if (_DissolveAmount > 0.0 && _Paint > 0.0)
                {
                    float mask = SAMPLE_TEXTURE2D(_MaskMap, sampler_MaskMap, maskUV).r;
                    mask *= VfxFbm(maskUV * float2(18.0, 9.0));
                    float erosion = _DissolveAmount * _Paint * smoothstep(0.24, 1.0, crossSection)
                        * lerp(1.3, 0.76, uv.x);
                    dissolve = smoothstep(erosion - _DissolveEdge, erosion + _DissolveEdge, mask);
                }
                float dryBrush = lerp(1.0, lerp(0.42, 1.0, smoothstep(0.26, 0.73, fibers)), _Paint * crossSection);
                float coreWidth = lerp(0.14, 0.23, _Paint);
                float coreAA = max(fwidth(crossSection), 0.025);
                float core = 1.0 - smoothstep(coreWidth, coreWidth + coreAA, crossSection);
                float warmBand = 1.0 - smoothstep(coreWidth, 0.62, crossSection);
                half3 ink = _BaseColor.rgb * lerp(0.46, 1.38, grain);
                ink = lerp(ink, _CoreColor.rgb * _CoreColor.a, warmBand * 0.46);
                half3 color = ink + core * _CoreEmission * lerp(0.26, 1.0, _Paint);
                return VfxPremultiply(color * input.color.rgb,
                    max(core, stroke * dissolve * dryBrush) * input.color.a * _BaseColor.a * _Intensity);
            }
            ENDHLSL
        }
    }
}
