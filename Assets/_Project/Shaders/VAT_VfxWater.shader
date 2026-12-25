Shader "VAT/VFX/Water"
{
    Properties
    {
        [HDR] _BaseColor("Body Color", Color) = (0.08,0.46,0.86,0.74)
        [HDR] _CoreColor("Highlight Color", Color) = (1.35,2,2.2,1)
        _Intensity("Intensity", Range(0, 2)) = 1
        [Toggle] _VertexTint("Use Vertex Tint", Float) = 0
        _Speed("Flow Speed", Range(0, 6)) = 1
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }
        Pass
        {
            Name "Water"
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
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            CBUFFER_START(UnityPerMaterial)
                half4 _BaseColor, _CoreColor;
                float _Intensity, _Speed, _VertexTint;
            CBUFFER_END

            half4 Fragment(VfxVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                input.color = lerp(half4(1, 1, 1, 1), input.color, _VertexTint);
                float2 uv = input.uv;
                float t = _Time.y * _Speed * 1.45;
                float flow = VfxFbm(uv * float2(8, 12) - float2(t, t * 0.45));
                float wave = 0.62 + 0.14 * sin(uv.x * 6.283 - t * 1.7) + (flow - 0.5) * 0.18;
                float crest = wave - uv.y;
                float sheet = smoothstep(-0.03, 0.055, crest) * smoothstep(0.0, 0.28, uv.y);
                float foam = exp(-abs(crest - 0.025) * lerp(18.0, 46.0, flow)) *
                    smoothstep(0.32, 0.63, VfxNoise(uv * float2(42, 20) - t));
                half3 viewWS = GetWorldSpaceNormalizeViewDir(input.positionWS);
                half3 normalWS = normalize(input.normalWS);
                normalWS *= dot(normalWS, viewWS) < 0 ? -1 : 1;
                Light sun = GetMainLight();
                half fresnel = pow(1.0 - saturate(dot(normalWS, viewWS)), 3.5);
                half specular = pow(saturate(dot(normalWS, SafeNormalize(sun.direction + viewWS))), 48.0);
                half3 color = lerp(_BaseColor.rgb * (0.57 + flow * 0.77), _CoreColor.rgb,
                    saturate(foam * _CoreColor.a + fresnel * 0.34)) + sun.color * specular * sheet * 0.9;
                return VfxPremultiply(color * input.color.rgb,
                    max(sheet * _BaseColor.a * (0.37 + fresnel * 0.35 + flow * 0.18), foam * 0.82) *
                    VfxEdges(uv, 0.12) * input.color.a * _Intensity);
            }
            ENDHLSL
        }
    }
}
