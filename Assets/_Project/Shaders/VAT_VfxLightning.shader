Shader "VAT/VFX/Lightning"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (0.14,0.45,2.6,1)
        [HDR] _CoreColor("Highlight Color", Color) = (2.6,3.1,4,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        [Toggle] _VertexTint("Use Vertex Tint", Float) = 0
        _Speed("Flow Speed", Range(0, 6)) = 1
        _SoftDepthDistance("Soft Spark Intersection (World Units)", Range(0, 1)) = 0.2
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
            #define VAT_VFX_SOFT_DEPTH 1
            #include "VAT_VfxCommon.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor, _CoreColor;
                float _Intensity, _Speed, _VertexTint, _SoftDepthDistance;
                float _Width;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                input.color = lerp(half4(1, 1, 1, 1), input.color, _VertexTint);
                float2 uv = input.uv;
                float t = _Time.y * _Speed;
                float frame = floor(t * 26.0);
                float lightning = 0.5 + (VfxNoise(float2(uv.x * 15.0, frame)) - 0.5) * 0.26;
                lightning += (VfxNoise(float2(uv.x * 37.0, frame + 19.0)) - 0.5) * 0.067;
                float distanceToBolt = abs(uv.y - lightning);
                float aa = max(fwidth(uv.y), 0.001);
                float core = 1.0 - smoothstep(_Width, _Width + aa, distanceToBolt);
                float halo = exp(-distanceToBolt * 27.0) * 0.68;
                float fiber = VfxFbm(float2(uv.x * 30.0 - t * 19.0, uv.y * 52.0));
                float pigment = distanceToBolt + (fiber - 0.5) * 0.038;
                float brush = (1.0 - smoothstep(_Width * 1.25, _Width * 4.4, pigment)) *
                    smoothstep(0.19, 0.64, fiber);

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
                float sparks = VfxSpark(uv * float2(26, 21) - float2(t * 12.0, t * 2.1), t, 0.84, 1.45);
                sparks *= (1.0 - smoothstep(0.11, 0.36, distanceToBolt)) * VfxSoftDepth(input, _SoftDepthDistance);
                half coverage = VfxEdges(uv, 0.09) * _Intensity * input.color.a * flicker;
                half3 paint = _BaseColor.rgb * _BaseColor.a * (halo + brush * 0.94);
                half3 whiteHot = lerp(_CoreColor.rgb, 3.7h, 0.68h) * core;
                return half4((paint + (whiteHot + _CoreColor.rgb * sparks) * _CoreColor.a)
                    * input.color.rgb * coverage, 0);
            }
            ENDHLSL
        }
    }
}
