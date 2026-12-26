Shader "VAT/AnimeCelLit"
{
    Properties
    {
        [MainTexture] _BaseMap("Base Map", 2D) = "white" {}
        [MainColor] _BaseColor("Base Color", Color) = (1, 1, 1, 1)
        [Toggle] _UseVertexColor("Multiply Vertex Colors", Float) = 0
        [Toggle] _AlphaClip("Alpha Clipping", Float) = 0
        _Cutoff("Alpha Cutoff", Range(0, 1)) = 0.5
        [Normal] _BumpMap("Fabric Normal", 2D) = "bump" {}
        _BumpScale("Fabric Relief", Range(0, 1)) = 0.3
        _ShadowColor("Warm Shadow Tint", Color) = (0.81, 0.76, 0.82, 1)
        _SkinShadowColor("Skin Shadow Tint", Color) = (0.96, 0.60, 0.53, 1)
        _MidColor("Midtone Tint", Color) = (0.84, 0.79, 0.86, 1)
        _DeepShadowColor("Deep Shadow Tint", Color) = (0.66, 0.57, 0.67, 1)
        [Toggle] _UseMidTone("Use Midtone (Three Bands)", Float) = 1
        _ShadowThreshold("Shadow Threshold", Range(0, 1)) = 0.16
        _LightThreshold("Light Threshold", Range(0, 1)) = 0.48
        _BandSoftness("Band Softness", Range(0, 0.15)) = 0.01
        _AmbientStrength("Probe Ambient", Range(0, 1)) = 0.24
        [Toggle] _FaceMode("Clean Face Shadow", Float) = 0
        _FaceShadowSoftness("Face Terminator Softness", Range(0.005, 0.3)) = 0.026
        _FaceNormalFlatten("Face Vertical Normal Reduction", Range(0, 1)) = 0.72
        [Enum(Cloth,0,Skin,1,Hair,3,Metal,4,Emissive,7,Iris,9,Leather,17)] _SurfaceStyle("Surface Style", Float) = 0
        [HideInInspector] _UseSurfaceIds("Use Mesh Surface IDs (UV1)", Float) = 0
        [Toggle] _HairSpecularEnabled("Anime Hair Highlight", Float) = 0
        [HDR] _HairSpecColor("Hair Sheen Color", Color) = (0.78, 0.87, 1, 1)
        _HairSpecStrength("Hair Sheen Strength", Range(0, 1)) = 0.52
        _HairSpecWidth("Hair Sheen Width", Range(0.01, 0.4)) = 0.10
        _HairSpecOffset("Hair Sheen Offset", Range(-1, 1)) = 0.17
        [HDR] _EmissionColor("Emission Tint", Color) = (1, 1, 1, 1)
        _EmissionStrength("HDR Emission Strength", Range(0, 12)) = 0
        [HDR] _RimColor("Rim Color", Color) = (1, 0.84, 0.72, 1)
        _RimStrength("Rim Strength", Range(0, 2)) = 0.40
        _RimPower("Rim Power", Range(1, 12)) = 2.2
        _RimThreshold("Rim Cut", Range(0, 1)) = 0.47
        _RimSoftness("Rim Edge Softness", Range(0.001, 0.2)) = 0.01
        [HDR] _CoolRimColor("Opposite Rim Color", Color) = (0.46, 0.62, 0.87, 1)
        _CoolRimStrength("Opposite Rim Strength", Range(0, 1)) = 0.16
        [Toggle] _OutlineEnabled("Ink Outline", Float) = 0
        _OutlineColor("Ink Color", Color) = (0.035, 0.024, 0.031, 1)
        _OutlineWidth("Ink Width (World Units)", Range(0, 0.05)) = 0.0035
        _OutlineMinDistance("Ink Near Distance", Float) = 2
        _OutlineMaxDistance("Ink Far Distance", Float) = 10
        _OutlineDistanceScale("Ink Distance Compensation", Range(0, 0.3)) = 0.16
    }

    SubShader
    {
        Tags { "RenderPipeline" = "UniversalPipeline" "RenderType" = "Opaque" "Queue" = "Geometry" }

        HLSLINCLUDE
        #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

        TEXTURE2D(_BaseMap);
        SAMPLER(sampler_BaseMap);

        CBUFFER_START(UnityPerMaterial)
            float4 _BaseMap_ST;
            half4 _BaseColor, _ShadowColor, _MidColor, _RimColor, _OutlineColor;
            half4 _DeepShadowColor, _SkinShadowColor, _HairSpecColor, _EmissionColor, _CoolRimColor;
            half _UseMidTone, _ShadowThreshold, _LightThreshold, _BandSoftness;
            half _AmbientStrength, _RimStrength, _RimPower, _OutlineEnabled;
            half _FaceMode, _FaceShadowSoftness, _FaceNormalFlatten;
            half _SurfaceStyle, _UseSurfaceIds, _HairSpecularEnabled, _HairSpecStrength, _HairSpecWidth, _HairSpecOffset;
            half _EmissionStrength, _RimThreshold, _RimSoftness, _CoolRimStrength;
            float _OutlineWidth, _OutlineMinDistance, _OutlineMaxDistance, _OutlineDistanceScale;
            half _BumpScale, _UseVertexColor;
            half _AlphaClip, _Cutoff;
        CBUFFER_END

        struct Attributes
        {
            float4 positionOS : POSITION;
            float3 normalOS : NORMAL;
            float4 tangentOS : TANGENT;
            float2 uv : TEXCOORD0;
            float2 surfaceUV : TEXCOORD1;
            half4 color : COLOR;
            UNITY_VERTEX_INPUT_INSTANCE_ID
        };

        struct GeometryVaryings
        {
            float4 positionCS : SV_POSITION;
            float3 normalWS : TEXCOORD0;
            float2 uv : TEXCOORD1;
            half alpha : TEXCOORD2;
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
            output.alpha = input.color.a;
            return output;
        }

        void ClipAlpha(half textureAlpha, half vertexAlpha)
        {
            if (_AlphaClip > 0.5h)
                clip(textureAlpha * _BaseColor.a * lerp(1.0h, vertexAlpha, _UseVertexColor) - _Cutoff);
        }

        void ClipBaseAlpha(float2 uv, half vertexAlpha)
        {
            if (_AlphaClip > 0.5h)
                ClipAlpha(SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, uv).a, vertexAlpha);
        }

        half4 NoColor(GeometryVaryings input) : SV_Target
        {
            ClipBaseAlpha(input.uv, input.alpha);
            return 0;
        }
        ENDHLSL

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForwardOnly" }

            HLSLPROGRAM
            #pragma target 3.5
            #pragma vertex CelVertex
            #pragma fragment CelFragment
            #pragma multi_compile_instancing
            #pragma multi_compile_fog
            #pragma shader_feature_local _NORMALMAP
            #pragma multi_compile _ _MAIN_LIGHT_SHADOWS _MAIN_LIGHT_SHADOWS_CASCADE _MAIN_LIGHT_SHADOWS_SCREEN
            #pragma multi_compile_fragment _ _SHADOWS_SOFT _SHADOWS_SOFT_LOW _SHADOWS_SOFT_MEDIUM _SHADOWS_SOFT_HIGH

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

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
                half4 vertexColor : TEXCOORD6;
                nointerpolation half surface : TEXCOORD7;
                float3 drape : TEXCOORD8;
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
                output.drape = input.positionOS.xyz * float3(length(TransformObjectToWorldDir(float3(1, 0, 0), false)),
                    length(TransformObjectToWorldDir(float3(0, 1, 0), false)),
                    length(TransformObjectToWorldDir(float3(0, 0, 1), false)));
                #if defined(_NORMALMAP)
                output.tangentWS = half4(TransformObjectToWorldDir(input.tangentOS.xyz),
                    input.tangentOS.w * GetOddNegativeScale());
                #endif
                output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                output.vertexColor = input.color;
                output.surface = _UseSurfaceIds > 0.5h ? input.surfaceUV.x : _SurfaceStyle;
                output.fog = ComputeFogFactor(position.positionCS.z);
                #if defined(REQUIRES_VERTEX_SHADOW_COORD_INTERPOLATOR)
                output.shadowCoord = GetShadowCoord(position);
                #endif
                return output;
            }

            half CelBand(half value, half threshold, half softness)
            {
                half width = max(max(softness, fwidth(value) * 0.7h), 0.001h);
                return smoothstep(threshold - width, threshold + width, value);
            }

            half2 FabricMarks(float3 p, float3 positionWS, float3 normalWS, half light, half leather)
            {
                float3 dx = ddx(positionWS), dy = ddy(positionWS);
                float bendX = dot(ddx(normalWS), dx) / max(dot(dx, dx), 1e-8);
                float bendY = dot(ddy(normalWS), dy) / max(dot(dy, dy), 1e-8);
                half hollow = smoothstep(0.5, 6.0, max(-bendX, -bendY));
                half terminator = smoothstep(-0.45h, 0.12h, light) * (1.0h - smoothstep(0.32h, 0.72h, light));
                float sections = sin(dot(p, float3(13.0, -4.0, 9.0))) * cos(dot(p, float3(5.0, 8.0, -13.0)));
                half creaseZone = max(hollow * (1.0h - smoothstep(0.38h, 0.8h, light)),
                    terminator * smoothstep(0.05, 0.62, sections) * 0.57h);
                float phase = dot(p, float3(8.0, 17.0, 6.0)) + 0.24 * sin(dot(p, float3(11.0, 6.0, -14.0)));
                float lineDist = abs(frac(phase) - 0.5);
                float taper = 0.18 + 0.82 * abs(sin(dot(p, float3(17.0, -5.0, 13.0))));
                half wedge = (1.0h - CelBand(lineDist, 0.23 * taper, 0.02h)) * creaseZone;
                half ink = (1.0h - CelBand(lineDist, 0.052 * taper, 0.012h)) * creaseZone;
                return half2(wedge, ink) * lerp(1.0h, 0.7h, leather);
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
                half3 geometricNormal = normalize(input.normalWS);
                half3 normal = geometricNormal;
                #if defined(_NORMALMAP)
                half3 tangent = normalize(input.tangentWS.xyz);
                half3 bitangent = cross(normal, tangent) * input.tangentWS.w;
                half3 detail = UnpackNormalScale(SAMPLE_TEXTURE2D(_BumpMap, sampler_BumpMap, input.uv), _BumpScale);
                normal = normalize(TransformTangentToWorld(detail, half3x3(tangent, bitangent, normal)));
                #endif
                half3 view = GetWorldSpaceNormalizeViewDir(input.positionWS);
                half surface = round(input.surface);
                half hair = 1.0h - step(0.5h, abs(surface - 3.0h));
                half metal = 1.0h - step(0.5h, abs(surface - 4.0h));
                half skin = step(0.5h, surface) * (1.0h - step(2.5h, surface));
                half iris = 1.0h - step(0.5h, abs(surface - 9.0h));
                half eye = iris + (1.0h - step(0.5h, abs(surface - 8.0h)));
                half emissive = 1.0h - step(0.5h, abs(surface - 7.0h));
                half leather = step(16.5h, surface) * (1.0h - step(20.5h, surface));

                half4 baseSample = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv);
                ClipAlpha(baseSample.a, input.vertexColor.a);
                half3 albedo = baseSample.rgb * _BaseColor.rgb * lerp(1.0h, input.vertexColor.rgb, _UseVertexColor);
                const half3 up = half3(0, 1, 0);
                half ndl = dot(normal, key.direction);
                half3 faceNormal = geometricNormal - up * dot(up, geometricNormal) * _FaceNormalFlatten;
                half faceFacing = dot(faceNormal, key.direction);
                half litSignal = ndl - (1.0h - key.shadowAttenuation) * 0.78h;
                half middle = CelBand(litSignal, _ShadowThreshold, _BandSoftness);
                half lit = CelBand(litSignal, max(_ShadowThreshold, _LightThreshold), _BandSoftness);
                half faceLit = CelBand(faceFacing, 0.22h, _FaceShadowSoftness) * lerp(0.78h, 1.0h, key.shadowAttenuation);
                half skinRegion = max(skin, _FaceMode);
                half3 warm = lerp(_ShadowColor.rgb, _SkinShadowColor.rgb, skinRegion);
                half3 shade = lerp(_DeepShadowColor.rgb, _MidColor.rgb, middle);
                half3 tones = lerp(lerp(warm, 1.0h, middle), lerp(shade, 1.0h, lit), _UseMidTone);
                tones = lerp(tones, lerp(warm, 1.0h, lerp(middle, lit, _UseMidTone)), skin);
                tones = lerp(tones, lerp(warm, 1.0h, max(faceLit, eye * 0.8h)), _FaceMode);
                half3 ambient = max(SampleSH(geometricNormal), half3(0.30h, 0.36h, 0.48h)) * _AmbientStrength;
                bool fabric = surface == 0.0h || surface == 5.0h || surface == 6.0h
                    || (surface >= 10.0h && surface < 14.0h) || (surface >= 16.0h && surface <= 20.0h);
                half darkSurface = (fabric || hair > 0.5h ? 1.0h - skinRegion : 0.0h)
                    * (1.0h - smoothstep(0.02h, 0.18h, Luminance(albedo)));
                ambient += half3(0.036h, 0.043h, 0.060h) * (fabric ? darkSurface * (1.0h - lit) : 0.0h);
                half3 lifted = albedo + half3(0.045h, 0.053h, 0.069h) * darkSurface;
                lifted = lerp(lifted, pow(max(lifted, 0.0h), 0.86h), skinRegion * (1.0h - eye));
                half3 color = lifted * (tones * key.color * key.distanceAttenuation + ambient);
                half2 folds = FabricMarks(input.drape, input.positionWS, geometricNormal, litSignal, leather);
                color *= 1.0h - (fabric ? 1.0h - skinRegion : 0.0h) * dot(folds, half2(0.30h, 0.37h));

                half3 halfDir = SafeNormalize(key.direction + view);
                half3 strand = up - geometricNormal * dot(up, geometricNormal);
                half strandLen = length(strand);
                half hairAngle = dot(strand / max(strandLen, 0.01h), halfDir);
                float crossLock = dot(input.drape, float3(48.0, 7.0, 31.0)) + dot(geometricNormal, half3(0.72h, 0.0h, 0.46h));
                half strandEdge = abs(frac(crossLock) - 0.5);
                half streak = 1.0h - CelBand(strandEdge, 0.115h, 0.02h);
                half jag = lerp(-0.035h, 0.048h, 1.0h - CelBand(strandEdge, 0.26h, 0.02h));
                half hairEdge = abs(hairAngle - _HairSpecOffset - jag);
                half hairBand = (1.0h - CelBand(hairEdge, _HairSpecWidth, 0.012h))
                    * CelBand(dot(geometricNormal, halfDir), 0.42h, 0.02h) * smoothstep(0.15h, 0.45h, strandLen);
                color *= 1.0h - hair * (0.14h * (1.0h - smoothstep(-0.7h, 0.15h, dot(geometricNormal, up)))
                    + 0.12h * streak);
                half sheen = hair * _HairSpecularEnabled * hairBand * _HairSpecStrength * lerp(0.55h, 1.0h, streak);
                half glint = metal * CelBand(dot(normal, halfDir), 0.88h, 0.018h) * 0.42h;
                half leatherSheen = leather * CelBand(dot(normal, halfDir), 0.91h, 0.035h) * 0.055h;
                color += (sheen * _HairSpecColor.rgb * (0.34h + albedo * 0.66h) + glint + leatherSheen)
                    * key.color * key.shadowAttenuation * smoothstep(-0.12h, 0.3h, ndl);

                half fresnel = pow(1.0h - saturate(dot(geometricNormal, view)), _RimPower);
                half rim = CelBand(fresnel, _RimThreshold, _RimSoftness);
                half rimFacing = dot(geometricNormal, key.direction);
                half sunSide = CelBand(rimFacing, 0.24h, 0.018h)
                    * lerp(0.65h, 1.0h, CelBand(rimFacing, 0.56h, 0.02h)) * key.shadowAttenuation;
                half backSide = CelBand(-rimFacing, 0.36h, 0.035h);
                color += rim * lerp(1.0h, 0.06h, _FaceMode) * (0.30h + lifted * 0.70h)
                    * (_RimColor.rgb * _RimStrength * sunSide + _CoolRimColor.rgb * _CoolRimStrength * backSide);
                half chroma = Max3(albedo.r, albedo.g, albedo.b) - Min3(albedo.r, albedo.g, albedo.b);
                half glowMask = max(emissive, iris * smoothstep(0.10h, 0.37h, chroma));
                color += albedo * _EmissionColor.rgb * (_EmissionStrength * glowMask);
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
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct OutlineVaryings
            {
                float4 positionCS : SV_POSITION;
                half fog : TEXCOORD0;
                float2 uv : TEXCOORD1;
                half4 vertexColor : TEXCOORD2;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            OutlineVaryings OutlineVertex(Attributes input)
            {
                OutlineVaryings output = (OutlineVaryings)0;
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
                float3 position = TransformObjectToWorld(input.positionOS.xyz);
                float3 normal = TransformObjectToWorldNormal(input.normalOS);
                float depth = -TransformWorldToView(position).z;
                float distanceScale = 1.0 + max(0.0, min(depth, _OutlineMaxDistance) - _OutlineMinDistance)
                    * _OutlineDistanceScale * (1.0 - unity_OrthoParams.w);
                float taper = lerp(1.0, 0.64, saturate(dot(normal, GetMainLight().direction) * 0.5 + 0.5));
                output.positionCS = TransformWorldToHClip(position + normal * (_OutlineWidth * distanceScale * taper * _OutlineEnabled));
                output.fog = ComputeFogFactor(output.positionCS.z);
                output.uv = TRANSFORM_TEX(input.uv, _BaseMap);
                output.vertexColor = input.color;
                return output;
            }

            half4 OutlineFragment(OutlineVaryings input) : SV_Target
            {
                clip(min(_OutlineEnabled - 0.5h, _OutlineWidth - 0.00001));
                half4 paint = SAMPLE_TEXTURE2D(_BaseMap, sampler_BaseMap, input.uv);
                ClipAlpha(paint.a, input.vertexColor.a);
                half3 baseInk = paint.rgb * _BaseColor.rgb * lerp(1.0h, input.vertexColor.rgb, _UseVertexColor);
                return half4(MixFog(_OutlineColor.rgb * (0.55h + 0.45h * baseInk), input.fog), 1);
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
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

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
                output.alpha = input.color.a;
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
                ClipBaseAlpha(input.uv, input.alpha);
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
