Shader "VAT/Anime VFX Lightning 3D"
{
    Properties
    {
        [MainColor] [HDR] _BaseColor("Electric Halo", Color) = (1, 0.55, 0.08, 0.8)
        [HDR] _CoreColor("Hot Core", Color) = (1, 0.95, 0.78, 1)
        _CoreStrength("Core Glow", Range(0, 12)) = 4
        _CorePower("Core Focus", Range(0.25, 8)) = 2
        _Flicker("Flicker Amount", Range(0, 1)) = 0.4
        _PulseSpeed("Pulse Speed", Range(0, 30)) = 15
        _DepthFade("Soft Intersection (World Units)", Range(0, 2)) = 0.15
        [Enum(Additive,1,Alpha,10)] _DstBlend("Blend Mode", Float) = 1
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }

        Pass
        {
            Name "Lightning"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One [_DstBlend], One OneMinusSrcAlpha
            Cull Back
            ZWrite Off

            HLSLPROGRAM
            #pragma vertex VfxVertex
            #pragma fragment VfxFragment
            #pragma multi_compile_instancing
            #include "VAT_AnimeVfx3DCommon.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor, _CoreColor;
                float _CoreStrength, _CorePower, _Flicker, _PulseSpeed, _DepthFade, _DstBlend;
            CBUFFER_END

            half4 VfxFragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                float phase = _Time.y * _PulseSpeed;
                float pulse = VfxNoise(float2(input.uv.x * 18.0 - phase, 1.0 + phase * 0.4));
                float intensity = 1.0 - _Flicker * (1.0 - pulse);
                float facing = VfxFacing(input);
                float core = pow(facing, _CorePower);
                float sheath = smoothstep(0.0, 0.35, facing);
                float ends = smoothstep(0.0, 0.075, min(input.uv.x, 1.0 - input.uv.x));
                half alpha = saturate(sheath * ends * intensity * _BaseColor.a * input.color.a
                                      * VfxDepthFade(input, _DepthFade));
                half3 color = (_BaseColor.rgb + _CoreColor.rgb * _CoreStrength * core) * input.color.rgb;
                return half4(color * alpha, alpha);
            }
            ENDHLSL
        }
    }
}
