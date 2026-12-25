Shader "VAT/WorldGrass"
{
    Properties
    {
        _BaseMap ("Textura", 2D) = "white" {}
        _Blade ("Lâmina", Color) = (.31,.48,.16,1)
        _Root ("Raiz", Color) = (.08,.14,.055,1)
    }

    SubShader
    {
        Tags { "RenderPipeline"="UniversalPipeline" "RenderType"="Opaque" }
        Cull Off
        Pass
        {
            HLSLPROGRAM
            #pragma vertex Vert
            #pragma fragment Frag
            #pragma multi_compile_fog
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            TEXTURE2D(_BaseMap);
            SAMPLER(sampler_BaseMap);
            CBUFFER_START(UnityPerMaterial)
            float4 _Blade, _Root;
            CBUFFER_END
            float _VATWorldWind;

            struct Attributes { float3 position : POSITION; float2 uv : TEXCOORD0; };
            struct Varyings {
                float4 position : SV_POSITION;
                float2 uv : TEXCOORD0;
                float3 world : TEXCOORD1;
                half fog : TEXCOORD2;
            };

            Varyings Vert(Attributes input)
            {
                Varyings o;
                o.world = TransformObjectToWorld(input.position);
                o.world.xz += float2(1, .5) * input.uv.y * sin(dot(o.world.xz, float2(.34, .19)) + _Time.y * 2.3)
                    * min(_VATWorldWind * .1, .38);
                o.position = TransformWorldToHClip(o.world);
                o.fog = ComputeFogFactor(o.position.z);
                o.uv = input.uv;
                return o;
            }

            half4 Frag(Varyings i) : SV_Target
            {
                Light sun = GetMainLight();
                half3 textureColor = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, i.world.xz * .32).rgb;
                half3 color = lerp(_Root.rgb, _Blade.rgb, i.uv.y) * (.55 + textureColor * .75);
                color *= SampleSH(half3(0,1,0)) + sun.color * (.23 + .58 * saturate(sun.direction.y));
                return half4(MixFog(color, i.fog), 1);
            }
            ENDHLSL
        }
    }
}
