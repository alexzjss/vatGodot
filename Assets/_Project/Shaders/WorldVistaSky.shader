Shader "VAT/WorldVistaSky"
{
    Properties
    {
        _Horizon ("Horizonte", Color) = (.65,.74,.78,1)
        _Zenith ("Zênite", Color) = (.14,.34,.57,1)
        _Cloud ("Nuvens", Color) = (.92,.94,.94,1)
        _SunTint ("Sol", Color) = (1,.86,.65,1)
        _SunDirection ("Direção solar", Vector) = (0,1,0,0)
    }

    SubShader
    {
        Tags { "Queue"="Background" "RenderType"="Background" "RenderPipeline"="UniversalPipeline" }
        Cull Off ZWrite Off
        Pass
        {
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            CBUFFER_START(UnityPerMaterial)
            float4 _Horizon, _Zenith, _Cloud, _SunTint, _SunDirection;
            CBUFFER_END

            struct Varyings { float4 position : SV_POSITION; float3 direction : TEXCOORD0; };

            Varyings Vert(float3 position : POSITION)
            {
                Varyings o;
                o.position = TransformObjectToHClip(position);
                o.direction = position;
                return o;
            }

            float CloudHash(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

            float CloudNoise(float2 p)
            {
                float2 i = floor(p), f = frac(p);
                f = f * f * (3 - 2 * f);
                return lerp(lerp(CloudHash(i), CloudHash(i + float2(1,0)), f.x),
                    lerp(CloudHash(i + float2(0,1)), CloudHash(i + 1), f.x), f.y);
            }

            half4 Frag(Varyings i) : SV_Target
            {
                float3 d = normalize(i.direction);
                float h = d.y;
                float3 sky = lerp(_Horizon.rgb, _Zenith.rgb, smoothstep(0, .8, h));
                float sun = saturate(dot(d, _SunDirection.xyz));
                sky += _SunTint.rgb * (.2 * pow(sun, 16) + 1.2 * smoothstep(.9994, .99985, sun));
                float2 p = d.xz * (2.6 / (abs(h) + .14)) + float2(_Time.y * .008, 0);
                float billows = CloudNoise(p) * .55 + CloudNoise(p * 2.13) * .28 +
                    CloudNoise(p * 4.19) * .12 + CloudNoise(p * 8.2) * .05;
                float lowBank = smoothstep(-.28, -.065, h) * (1 - smoothstep(.04, .23, h));
                float ceiling = smoothstep(.04, .15, h) * (1 - smoothstep(.58, .82, h));
                float cloud = smoothstep(.36, .64, billows) * lowBank +
                    smoothstep(.52, .72, billows) * ceiling;
                float3 litCloud = _Cloud.rgb * lerp(.54, 1.13, smoothstep(.39, .75, billows));
                litCloud += _SunTint.rgb * (.13 * pow(sun, 5));
                return half4(lerp(sky, litCloud, saturate(cloud * .92)), 1);
            }
            ENDHLSL
        }
    }
}
