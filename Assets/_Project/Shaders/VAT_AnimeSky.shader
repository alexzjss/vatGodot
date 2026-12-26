Shader "VAT/AnimeSky"
{
    Properties
    {
        _Zenith("Cobalt Zenith", Color) = (0.16, 0.33, 0.65, 1)
        _MidSky("Cerulean Sky", Color) = (0.40, 0.67, 0.86, 1)
        _Horizon("Peach Horizon", Color) = (0.86, 0.68, 0.53, 1)
        _SunDirection("Direction Toward Sun", Vector) = (0.63, 0.39, -0.67, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Background" "RenderType" = "Background" "RenderPipeline" = "UniversalPipeline" "PreviewType" = "Skybox" }
        Cull Off
        ZWrite Off

        Pass
        {
            HLSLPROGRAM
            #pragma vertex SkyVertex
            #pragma fragment SkyFragment
            #pragma multi_compile_instancing
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _Zenith, _MidSky, _Horizon, _SunDirection;
            CBUFFER_END

            struct Attributes
            {
                float3 positionOS : POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float3 direction : TEXCOORD0;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            Varyings SkyVertex(Attributes input)
            {
                Varyings output;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
                output.positionCS = TransformObjectToHClip(input.positionOS);
                output.direction = input.positionOS;
                return output;
            }

            float CloudHash(float2 p)
            {
                float3 q = frac(p.xyx * 0.1031);
                q += dot(q, q.yzx + 33.33);
                return frac((q.x + q.y) * q.z);
            }

            float CloudNoise(float2 p)
            {
                float2 cell = floor(p), f = frac(p);
                f = f * f * (3.0 - 2.0 * f);
                return lerp(lerp(CloudHash(cell), CloudHash(cell + float2(1, 0)), f.x),
                    lerp(CloudHash(cell + float2(0, 1)), CloudHash(cell + 1.0), f.x), f.y);
            }

            half4 SkyFragment(Varyings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                float3 ray = normalize(input.direction);
                float y = max(0.0, ray.y);
                float3 sun = normalize(_SunDirection.xyz);
                float sunFacing = dot(ray, sun);
                float3 sky = lerp(_Horizon.rgb, _MidSky.rgb, smoothstep(0.0, 0.34, y));
                sky = lerp(sky, _Zenith.rgb, smoothstep(0.18, 0.92, y));
                sky += float3(0.26, 0.115, 0.032) * pow(saturate(sunFacing * 0.72 + 0.28), 4.0)
                    * (1.0 - smoothstep(0.28, 0.72, y));

                float2 wind = ray.xz / max(0.16, y + 0.15);
                float2 p = float2(wind.x * 1.65 + wind.y * 0.85, wind.y * 6.2 - wind.x * 1.45);
                float clouds = CloudNoise(p) * 0.68 + CloudNoise(p * 2.13 + 8.0) * 0.24
                    + CloudNoise(p * 4.2 - 5.0) * 0.08;
                float cloudFade = smoothstep(0.012, 0.08, y) * (1.0 - smoothstep(0.28, 0.59, y));
                float mist = smoothstep(0.52, 0.75, clouds) * cloudFade;
                float3 cloudTint = lerp(float3(0.69, 0.63, 0.68), float3(1.05, 0.79, 0.55),
                    smoothstep(-0.22, 0.93, sunFacing));
                sky = lerp(sky, cloudTint, mist * 0.74);
                sky += float3(0.78, 0.36, 0.105) * pow(saturate(sunFacing), 56.0);
                float sunDisk = smoothstep(0.99944, 0.99963, sunFacing);
                sky += float3(5.0, 3.1, 1.45) * sunDisk * (1.0 - mist * 0.25);
                return half4(sky, 1.0);
            }
            ENDHLSL
        }
    }
    Fallback Off
}
