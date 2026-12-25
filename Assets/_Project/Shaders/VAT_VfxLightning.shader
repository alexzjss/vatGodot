Shader "VAT/VFX/Lightning"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (0.14,0.45,2.6,1)
        [HDR] _CoreColor("Highlight Color", Color) = (2.6,3.1,4,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        [Toggle] _VertexTint("Use Vertex Tint", Float) = 0
        _Speed("Flow Speed", Range(0, 6)) = 1
        _Width("Core Width", Range(0.002, 0.04)) = 0.011
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }
        Pass
        {
            Name "Lightning"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One One, Zero One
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
                float _Width;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                input.color = lerp(half4(1, 1, 1, 1), input.color, _VertexTint);
                float2 uv = input.uv;
                float frame = floor(_Time.y * _Speed * 26.0);
                float lightning = 0.5 + (VfxNoise(float2(uv.x * 15.0, frame)) - 0.5) * 0.26;
                lightning += (VfxNoise(float2(uv.x * 37.0, frame + 19.0)) - 0.5) * 0.067;
                float distanceToBolt = abs(uv.y - lightning);
                float aa = max(fwidth(uv.y), 0.001);
                float core = 1.0 - smoothstep(_Width, _Width + aa, distanceToBolt);
                float halo = exp(-distanceToBolt * 27.0) * 0.68;

                [unroll] for (int i = 0; i < 3; i++)
                {
                    float start = 0.12 + i * 0.23 + VfxHash(float2(i, frame)) * 0.075;
                    float direction = (i == 1 ? -1.0 : 1.0);
                    float along = saturate((uv.x - start) * 4.1);
                    float root = 0.5 + (VfxNoise(float2(start * 15.0, frame)) - 0.5) * 0.26;
                    root += (VfxNoise(float2(start * 37.0, frame + 19.0)) - 0.5) * 0.067;
                    float branch = root + direction * along * (0.22 + 0.15 * VfxHash(float2(frame, i)));
                    branch += (VfxNoise(float2(uv.x * 29.0, frame + i * 7.0)) - 0.5) * 0.12 * along;
                    float d = abs(uv.y - branch);
                    float taper = (1.0 - along) * smoothstep(0.0, 0.08, along);
                    core = max(core, (1.0 - smoothstep(_Width * taper * 0.62, _Width * taper * 0.62 + aa, d)) * taper);
                    halo = max(halo, exp(-d * 43.0) * taper * 0.48);
                }
                float flicker = lerp(0.55, 1.3, VfxHash(float2(frame, 7.0)));
                half coverage = VfxEdges(uv, 0.09) * _Intensity * input.color.a * flicker;
                return half4((_BaseColor.rgb * _BaseColor.a * halo +
                    _CoreColor.rgb * _CoreColor.a * core) * input.color.rgb * coverage, 0);
            }
            ENDHLSL
        }
    }
}
