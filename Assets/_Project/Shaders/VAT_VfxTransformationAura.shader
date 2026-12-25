Shader "VAT/VFX/Transformation Aura"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (1.8,0.71,0.08,1)
        [HDR] _CoreColor("Highlight Color", Color) = (3.1,2.45,1.25,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        [Toggle] _VertexTint("Use Vertex Tint", Float) = 0
        _Speed("Flow Speed", Range(0, 6)) = 1
        _Pulse("Pulse Strength", Range(0, 1)) = 0.2
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }
        Pass
        {
            Name "TransformationAura"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One One, Zero One
            Cull Back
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
                float _Pulse;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                input.color = lerp(half4(1, 1, 1, 1), input.color, _VertexTint);
                float2 uv = input.uv;
                float t = _Time.y * _Speed;
                half3 eye = GetWorldSpaceNormalizeViewDir(input.positionWS);
                float rim = pow(1.0 - saturate(dot(normalize(input.normalWS), eye)), 2.7);
                float rise = uv.y * 5.0 - t * 1.8;
                float stream = VfxFbm(float2(uv.x * 21.0, rise));
                float strands = smoothstep(0.38, 0.82, stream) * (0.5 + 0.5 * VfxNoise(float2(uv.x * 36.0, rise * 0.9)));
                float pulse = 1.0 + _Pulse * (sin(t * 8.0) * 0.68 + sin(t * 14.0) * 0.32);
                float envelope = smoothstep(0.0, 0.13, uv.y) * smoothstep(0.0, 0.23, 1.0 - uv.y);
                half3 light = _BaseColor.rgb * _BaseColor.a * (rim * 0.32 + strands * 0.23) +
                    _CoreColor.rgb * _CoreColor.a * pow(rim * strands, 1.65) * 0.55;
                return half4(light * input.color.rgb * envelope * _Intensity * pulse * input.color.a, 0);
            }
            ENDHLSL
        }
    }
}
