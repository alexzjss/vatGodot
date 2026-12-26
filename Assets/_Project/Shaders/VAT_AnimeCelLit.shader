Shader "VAT/AnimeCelLit"
{
    Properties
    {
        [MainTexture] _BaseMap("Base Map", 2D) = "white" {}
        [MainColor] _BaseColor("Base Color", Color) = (1, 1, 1, 1)
        [Normal] _BumpMap("Fabric Normal", 2D) = "bump" {}
        [NoScaleOffset] _FaceSDF("Face SDF (R/G)", 2D) = "white" {}
        [Toggle] _UseFaceSDF("Directional Face Shadow", Float) = 0
        [Toggle] _AlphaCutout("Face Layer Cutout", Float) = 0
        _BumpScale("Fabric Relief", Range(0, 1)) = 0.3
        _ShadowColor("Warm Shadow Tint", Color) = (0.52, 0.29, 0.31, 1)
        _MidColor("Midtone Tint", Color) = (0.86, 0.69, 0.62, 1)
        [Toggle] _UseMidTone("Use Midtone (Three Bands)", Float) = 1
        _ShadowThreshold("Shadow Threshold", Range(0, 1)) = 0.35
        _LightThreshold("Light Threshold", Range(0, 1)) = 0.62
        _BandSoftness("Band Softness", Range(0, 0.15)) = 0.025
        _AmbientStrength("Probe Ambient", Range(0, 1)) = 0.35
        [HDR] _RimColor("Rim Color", Color) = (1, 0.84, 0.72, 1)
        _RimStrength("Rim Strength", Range(0, 2)) = 0.25
        _RimPower("Rim Power", Range(1, 12)) = 4
        [Toggle] _OutlineEnabled("Ink Outline", Float) = 0
        _OutlineColor("Ink Color", Color) = (0.035, 0.024, 0.031, 1)
        _OutlineWidth("Ink Width (World Units)", Range(0, 0.05)) = 0.008
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Opaque" "Queue" = "Geometry" }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        CBUFFER_START(UnityPerMaterial)
            float4 _BaseMap_ST;
            half4 _BaseColor, _ShadowColor, _MidColor, _RimColor, _OutlineColor;
            half _UseMidTone, _ShadowThreshold, _LightThreshold, _BandSoftness;
            half _AmbientStrength, _RimStrength, _RimPower, _OutlineEnabled;
            float _OutlineWidth;
            half _BumpScale;
            half _UseFaceSDF, _AlphaCutout;
        CBUFFER_END
        TEXTURE2D(_BaseMap);
        SAMPLER(sampler_BaseMap);

        void ClipFaceLayer(half alpha)
        {
            if (_AlphaCutout > 0.5h)
                clip(alpha - 0.45h);
        }

        struct Attributes
        {
            float4 positionOS : POSITION;
            float3 normalOS : NORMAL;
            float4 tangentOS : TANGENT;
            float2 uv : TEXCOORD0;
            UNITY_VERTEX_INPUT_INSTANCE_ID
        };

        struct GeometryVaryings
        {
            float4 positionCS : SV_POSITION;
            float3 normalWS : TEXCOORD0;
            float2 uv : TEXCOORD1;
            UNITY_VERTEX_OUTPUT_STEREO
        };

        GeometryVaryings GeometryVertex(Attributes input)
        {
            GeometryVaryings output = (GeometryVaryings)0;
            UNITY_SETUP_INSTANCE_ID(input);
            UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
            output.positionCS = TransformObjectToHClip(input.positionOS.xyz);
            output.normalWS = TransformObjectToWorldNormal(input.normalOS);
            output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
            return output;
        }

        half4 NoColor(GeometryVaryings input) : SV_Target
        {
            if (_AlphaCutout > 0.5h)
                ClipFaceLayer(SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv).a);
            return 0;
        }
        ENDHLSL

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForwardOnly" }

            HLSLPROGRAM
            #pragma vertex CelVertex
            #pragma fragment CelFragment
            #pragma multi_compile_instancing
            #pragma multi_compile_fog
            #pragma shader_feature_local _NORMALMAP
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            TEXTURE2D(_FaceSDF);
            SAMPLER(sampler_FaceSDF);
            #if defined(_NORMALMAP)
            TEXTURE2D(_BumpMap);
            SAMPLER(sampler_BumpMap);
            #endif

            struct CelVaryings
            {
                float4 positionCS : SV_POSITION;
                float3 positionWS : TEXCOORD0;
                float3 normalWS : TEXCOORD1;
                float2 uv : TEXCOORD2;
                half fog : TEXCOORD3;
                #if defined(_NORMALMAP)
                half4 tangentWS : TEXCOORD5;
                #endif
                #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                float4 shadowCoord : TEXCOORD4;
                #endif
                UNITY_VERTEX_OUTPUT_STEREO
            };

            CelVaryings CelVertex(Attributes input)
            {
                CelVaryings output = (CelVaryings)0;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
                VertexPositionInputs position = GetVertexPositionInputs(input.positionOS.xyz);
                output.positionCS = position.positionCS;
                output.positionWS = position.positionWS;
                output.normalWS = TransformObjectToWorldNormal(input.normalOS);
                #if defined(_NORMALMAP)
                output.tangentWS = half4(TransformObjectToWorldDir(input.tangentOS.xyz),
                    input.tangentOS.w * GetOddNegativeScale());
                #endif
                output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                output.fog = ComputeFogFactor(position.positionCS.z);
                #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                output.shadowCoord = GetShadowCoord(position);
                #endif
                return output;
            }

            half CelBand(half value, half threshold)
            {
                half width = max(max(_BandSoftness, fwidth(value) * 0.5h), 0.001h);
                return smoothstep(threshold - width, threshold + width, value);
            }

            half4 CelFragment(CelVaryings input) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(input);
                float4 shadowCoord = 0;
                #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                shadowCoord = input.shadowCoord;
                #elif defined(MAIN_LIGHT_CALCULATE_SHADOWS)
                shadowCoord = TransformWorldToShadowCoord(input.positionWS);
                #endif
                Light key = GetMainLight(shadowCoord);
                half3 normal = normalize(input.normalWS);
                #if defined(_NORMALMAP)
                half3 tangent = normalize(input.tangentWS.xyz);
                half3 bitangent = cross(normal, tangent) * input.tangentWS.w;
                half3 detail = UnpackNormalScale(SAMPLE_TEXTURE2D(_BumpMap, sampler_BumpMap, input.uv), _BumpScale);
                normal = normalize(TransformTangentToWorld(detail, half3x3(tangent, bitangent, normal)));
                #endif
                half3 view = GetWorldSpaceNormalizeViewDir(input.positionWS);
                half facing = saturate(dot(normal, key.direction)) * key.shadowAttenuation;
                if (_UseFaceSDF > 0.5h)
                {
                    float3 localLight = TransformWorldToObjectDir(key.direction);
                    half2 distances = SAMPLE_TEXTURE2D(_FaceSDF, sampler_FaceSDF, input.uv).rg;
                    half distance = localLight.x > 0.0 ? distances.g : distances.r;
                    half threshold = 0.5h - 0.5h * localLight.z;
                    facing = CelBand(distance, threshold) * key.shadowAttenuation;
                }
                half shadow = CelBand(facing, _ShadowThreshold);
                half light = CelBand(facing, max(_LightThreshold, _ShadowThreshold + 0.001h));
                half3 tones = lerp(_ShadowColor.rgb, 1.0h, shadow);
                half3 threeTones = lerp(lerp(_ShadowColor.rgb, _MidColor.rgb, shadow), 1.0h, light);
                tones = lerp(tones, threeTones, _UseMidTone);
                half4 baseColor = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv);
                ClipFaceLayer(baseColor.a);
                half3 albedo = baseColor.rgb * _BaseColor.rgb;
                half3 ambient = SampleSH(normal) * _AmbientStrength;
                half rim = pow(1.0h - saturate(dot(normal, view)), _RimPower) * _RimStrength;
                half3 color = albedo * (tones * key.color * key.distanceAttenuation + ambient)
                            + _RimColor.rgb * rim;
                return half4(MixFog(color, input.fog), 1);
            }
            ENDHLSL
        }

        Pass
        {
            Name "InkOutline"
            Tags { "LightMode" = "SRPDefaultUnlit" }
            Cull Front
            ZWrite Off

            HLSLPROGRAM
            #pragma vertex OutlineVertex
            #pragma fragment OutlineFragment
            #pragma multi_compile_instancing
            #pragma multi_compile_fog

            struct OutlineVaryings
            {
                float4 positionCS : SV_POSITION;
                half fog : TEXCOORD0;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            OutlineVaryings OutlineVertex(Attributes input)
            {
                OutlineVaryings output = (OutlineVaryings)0;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
                float3 position = TransformObjectToWorld(input.positionOS.xyz);
                float3 normal = TransformObjectToWorldNormal(input.normalOS);
                output.positionCS = TransformWorldToHClip(position + normal * _OutlineWidth * _OutlineEnabled);
                output.fog = ComputeFogFactor(output.positionCS.z);
                return output;
            }

            half4 OutlineFragment(OutlineVaryings input) : SV_Target
            {
                clip(min(_OutlineEnabled - 0.5h, _OutlineWidth - 0.00001));
                return half4(MixFog(_OutlineColor.rgb, input.fog), 1);
            }
            ENDHLSL
        }

        Pass
        {
            Name "ShadowCaster"
            Tags { "LightMode" = "ShadowCaster" }
            ColorMask 0

            HLSLPROGRAM
            #pragma vertex ShadowVertex
            #pragma fragment NoColor
            #pragma multi_compile_instancing
            #pragma multi_compile_vertex _ _CASTING_PUNCTUAL_LIGHT_SHADOW
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Shadows.hlsl"

            float3 _LightDirection;
            float3 _LightPosition;

            GeometryVaryings ShadowVertex(Attributes input)
            {
                GeometryVaryings output = (GeometryVaryings)0;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
                float3 position = TransformObjectToWorld(input.positionOS.xyz);
                float3 normal = TransformObjectToWorldNormal(input.normalOS);
                #if defined(_CASTING_PUNCTUAL_LIGHT_SHADOW)
                float3 direction = normalize(_LightPosition - position);
                #else
                float3 direction = _LightDirection;
                #endif
                output.positionCS = ApplyShadowClamping(TransformWorldToHClip(ApplyShadowBias(position, normal, direction)));
                output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                return output;
            }
            ENDHLSL
        }

        Pass
        {
            Name "DepthOnly"
            Tags { "LightMode" = "DepthOnly" }
            ColorMask 0

            HLSLPROGRAM
            #pragma vertex GeometryVertex
            #pragma fragment NoColor
            #pragma multi_compile_instancing
            ENDHLSL
        }

        Pass
        {
            Name "DepthNormals"
            Tags { "LightMode" = "DepthNormalsOnly" }

            HLSLPROGRAM
            #pragma vertex GeometryVertex
            #pragma fragment DepthNormalsFragment
            #pragma multi_compile_instancing
            #pragma multi_compile_fragment _ _GBUFFER_NORMALS_OCT
            #include "Packages/com.unity.render-pipelines.core/ShaderLibrary/Packing.hlsl"

            half4 DepthNormalsFragment(GeometryVaryings input) : SV_Target
            {
                if (_AlphaCutout > 0.5h)
                    ClipFaceLayer(SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv).a);
                float3 normal = normalize(input.normalWS);
                #if defined(_GBUFFER_NORMALS_OCT)
                return half4(PackFloat2To888(saturate(PackNormalOctQuadEncode(normal) * 0.5 + 0.5)), 0);
                #else
                return half4(normal, 0);
                #endif
            }
            ENDHLSL
        }
    }
}
