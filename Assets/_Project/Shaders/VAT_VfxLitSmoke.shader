Shader "VAT/VFX/Lit Smoke"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (0.38,0.39,0.43,0.8)
        [HDR] _CoreColor("Highlight Color", Color) = (0.91,0.82,0.69,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        [Toggle] _VertexTint("Use Vertex Tint", Float) = 0
        _Speed("Flow Speed", Range(0, 6)) = 1
        _SoftDepthDistance("Soft Smoke Intersection (World Units)", Range(0, 1)) = 0.2
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }
        Pass
        {
            Name "LitSmoke"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One OneMinusSrcAlpha, One OneMinusSrcAlpha
            Cull Off
            ZWrite Off

            HLSLPROGRAM
            #pragma target 3.0
            #pragma vertex VfxVertex
            #pragma fragment Fragment
            #pragma multi_compile_instancing
            #define VAT_VFX_SOFT_DEPTH 1
            #include "VAT_VfxCommon.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor, _CoreColor;
                float _Intensity, _Speed, _VertexTint, _SoftDepthDistance;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                UNITY_SETUP_INSTANCE_ID(input);
                input.color = lerp(half4(1, 1, 1, 1), input.color, _VertexTint);
                float2 uv = input.uv;
                float t = _Time.y * _Speed;
                float2 p = uv * 4.4 - t * float2(0.34, 0.73);
                float turbulence = VfxFbm(p * 0.61);
                p += float2(turbulence, VfxNoise(p * 0.5 + 17.0)) * 1.45;
                float density = VfxFbm(p);
                float2 centered = uv - 0.5;
                float radius = length(centered);
                float profile = smoothstep(0.05, 0.76, 1.0 - radius * 2.05 + (density - 0.5) * 1.3);
                half3 normalOS = normalize(half3(centered * 1.8, sqrt(saturate(1.0 - radius * radius * 3.24))));
                half3 normalWS = TransformObjectToWorldNormal(normalOS);
                half3 eye = GetWorldSpaceNormalizeViewDir(input.positionWS);
                normalWS *= dot(input.normalWS, eye) < 0 ? -1 : 1;
                Light sun = GetMainLight();
                half diffuse = saturate(dot(normalWS, sun.direction) * 0.58 + 0.42);
                half rim = pow(1.0 - saturate(dot(normalWS, eye)), 2.4) * diffuse;
                half3 ambient = max(SampleSH(normalWS), 0.09);
                half3 color = _BaseColor.rgb * (ambient + diffuse * sun.color * (0.32 + density * 0.5)) +
                    _CoreColor.rgb * rim * _CoreColor.a * sun.color * 0.37;
                float depthFade = VfxSoftDepth(input, _SoftDepthDistance);
                return VfxPremultiply(color * input.color.rgb,
                    profile * smoothstep(0.14, 0.77, density) * _BaseColor.a * VfxEdges(uv, 0.15) *
                    input.color.a * _Intensity * depthFade);
            }
            ENDHLSL
        }
    }
}
