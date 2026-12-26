Shader "VAT/Anime VFX Trail"
{
    Properties
    {
        [MainTexture] _BaseMap("Trail Texture (RGBA)", 2D) = "white" {}
        [MainColor] [HDR] _BaseColor("Paint Color", Color) = (0.25, 0.55, 1, 0.85)
        [HDR] _CoreColor("Core Color", Color) = (1, 0.88, 0.72, 1)
        _CoreStrength("Core Glow", Range(0, 8)) = 2
        _CoreWidth("Core Width", Range(0, 1)) = 0.3
        _EdgeSoftness("Edge Softness", Range(0.01, 1)) = 0.35
        _EdgeRoughness("Painted Edge Roughness", Range(0, 0.5)) = 0.16
        _BrushScale("Brush Detail", Range(1, 64)) = 18
        _EndFade("End Fade", Range(0, 0.5)) = 0.12
        [Enum(Additive,1,Alpha,10)] _DstBlend("Blend Mode", Float) = 1
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Transparent" "Queue" = "Transparent" }

        Pass
        {
            Name "Trail"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Blend One [_DstBlend], One OneMinusSrcAlpha
            Cull Off
            ZWrite Off

            HLSLPROGRAM
            #pragma vertex TrailVertex
            #pragma fragment TrailFragment
            #pragma multi_compile_instancing
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);

            CBUFFER_START(UnityPerMaterial)
                float4 _BaseMap_ST;
                half4 _BaseColor, _CoreColor;
                half _CoreStrength, _CoreWidth, _EdgeSoftness, _EdgeRoughness, _BrushScale, _EndFade, _DstBlend;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv : TEXCOORD0;
                half4 color : COLOR;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                half4 color : COLOR;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            Varyings TrailVertex(Attributes input)
            {
                Varyings output = (Varyings)0;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
                output.uv = input.uv;
                output.color = input.color;
                return output;
            }

            float BrushHash(float cell)
            {
                return frac(sin(cell * 91.3 + 19.2) * 43758.5453);
            }

            half4 TrailFragment(Varyings input) : SV_Target
            {
                float brush = input.uv.x * _BrushScale;
                float cell = floor(brush);
                float phase = frac(brush);
                float side = step(0.5, input.uv.y) * 13.0;
                float grain = lerp(BrushHash(cell + side), BrushHash(cell + side + 1.0),
                                   phase * phase * (3.0 - 2.0 * phase));
                float distance = abs(input.uv.y * 2.0 - 1.0);
                float edge = distance + (grain - 0.5) * _EdgeRoughness;
                float width = max(_EdgeSoftness, fwidth(distance));
                half coverage = 1.0 - smoothstep(1.0 - width, 1.0, edge);
                half ends = _EndFade > 0.0
                    ? smoothstep(0.0, _EndFade, min(input.uv.x, 1.0 - input.uv.x))
                    : 1.0;
                half4 paint = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, TRANSFORM_TEX(input.uv, _BaseMap));
                half alpha = saturate(coverage * ends * paint.a * _BaseColor.a * input.color.a);
                half core = _CoreWidth > 0.0
                    ? 1.0 - smoothstep(0.0, _CoreWidth, distance)
                    : 0.0;
                half3 color = (paint.rgb * _BaseColor.rgb + core * _CoreColor.rgb * _CoreStrength)
                            * input.color.rgb;
                return half4(color * alpha, alpha);
            }
            ENDHLSL
        }
    }
}
