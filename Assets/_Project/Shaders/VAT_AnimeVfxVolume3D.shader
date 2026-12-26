Shader "VAT/Anime VFX Volume 3D"
{
    Properties
    {
        [MainColor] [HDR] _BaseColor("Volume Color", Color) = (0.25, 0.55, 1, 0.4)
        [HDR] _RimColor("Rim Color", Color) = (0.7, 0.9, 1, 1)
        _RimStrength("Rim Glow", Range(0, 8)) = 2
        _RimPower("Fresnel Power", Range(0.25, 8)) = 2.5
        _Density("Density", Range(0, 1)) = 0.55
        _NoiseScale("World Noise Scale", Range(0.1, 16)) = 3
        _Flow("World Flow (XYZ)", Vector) = (0.1, -0.65, 0.2, 0)
        [Enum(UnityEngine.Rendering.CullMode)] _Cull("Cull Mode", Float) = 0
        _DepthFade("Soft Intersection (World Units)", Range(0, 2)) = 0.15
        [Enum(Additive,1,Alpha,10)] _DstBlend("Blend Mode", Float) = 10
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }

        Pass
        {
            Name "Volume"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One [_DstBlend], One OneMinusSrcAlpha
            Cull [_Cull]
            ZWrite Off

            HLSLPROGRAM
            #pragma vertex VfxVertex
            #pragma fragment VfxFragment
            #pragma multi_compile_instancing
            #include "VAT_AnimeVfx3DCommon.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _Flow;
                half4 _BaseColor, _RimColor;
                float _RimStrength, _RimPower, _Density, _NoiseScale, _DepthFade, _DstBlend, _Cull;
            CBUFFER_END

            half4 VfxFragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                float3 flow = input.positionWS * _NoiseScale + _Flow.xyz * _Time.y;
                float clouds = VfxNoise(flow.xz + flow.y * float2(0.63, -0.81));
                clouds = 0.68 * clouds + 0.32 * VfxNoise(flow.yz * 2.13 + flow.x);
                float rim = pow(1.0 - VfxFacing(input), _RimPower);
                float density = _Density * smoothstep(0.2, 0.8, clouds);
                half alpha = saturate((density + rim * _RimColor.a) * _BaseColor.a * input.color.a
                                      * VfxDepthFade(input, _DepthFade));
                half3 color = lerp(_BaseColor.rgb * (0.55 + density), _RimColor.rgb * _RimStrength, rim);
                return half4(color * input.color.rgb * alpha, alpha);
            }
            ENDHLSL
        }
    }
}
