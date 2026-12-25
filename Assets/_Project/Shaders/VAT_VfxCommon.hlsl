#ifndef VAT_VFX_COMMON
#define VAT_VFX_COMMON

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#if defined(VAT_VFX_SOFT_DEPTH)
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"
#endif

struct VfxAttributes
{
    float4 positionOS : POSITION;
    float3 normalOS : NORMAL;
    float2 uv : TEXCOORD0;
    half4 color : COLOR;
    UNITY_VERTEX_INPUT_INSTANCE_ID
};

struct VfxVaryings
{
    float4 positionCS : SV_POSITION;
    float2 uv : TEXCOORD0;
    float3 positionWS : TEXCOORD1;
    half3 normalWS : TEXCOORD2;
    half4 color : COLOR;
    UNITY_VERTEX_INPUT_INSTANCE_ID
    UNITY_VERTEX_OUTPUT_STEREO
};

VfxVaryings VfxVertex(VfxAttributes input)
{
    VfxVaryings output = (VfxVaryings)0;
    UNITY_SETUP_INSTANCE_ID(input);
    UNITY_TRANSFER_INSTANCE_ID(input, output);
    UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
    output.positionWS = TransformObjectToWorld(input.positionOS.xyz);
    output.positionCS = TransformWorldToHClip(output.positionWS);
    output.normalWS = TransformObjectToWorldNormal(input.normalOS);
    output.uv = input.uv;
    output.color = input.color;
    return output;
}

float VfxHash(float2 p)
{
    float3 q = frac(float3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return frac((q.x + q.y) * q.z);
}

float VfxNoise(float2 p)
{
    float2 cell = floor(p);
    float2 t = frac(p);
    t = t * t * (3.0 - 2.0 * t);
    return lerp(lerp(VfxHash(cell), VfxHash(cell + float2(1, 0)), t.x),
                lerp(VfxHash(cell + float2(0, 1)), VfxHash(cell + 1.0), t.x), t.y);
}

float VfxFbm(float2 p)
{
    return 0.57 * VfxNoise(p) + 0.29 * VfxNoise(p * 2.03 + 17.1) +
           0.14 * VfxNoise(p * 4.11 - 9.7);
}

float VfxEdges(float2 uv, float width)
{
    return smoothstep(0, width, uv.x) * smoothstep(0, width, 1.0 - uv.x) *
           smoothstep(0, width, uv.y) * smoothstep(0, width, 1.0 - uv.y);
}

half4 VfxPremultiply(half3 color, half coverage)
{
    half alpha = saturate(coverage);
    return half4(color * alpha, alpha);
}

#if defined(VAT_VFX_SOFT_DEPTH)
float VfxSoftDepth(VfxVaryings input, float fadeDistance)
{
    if (fadeDistance <= 0.0) return 1.0;
    float rawDepth = SampleSceneDepth(GetNormalizedScreenSpaceUV(input.positionCS));
    float eyeDepth = -TransformWorldToView(input.positionWS).z;
    float sceneDepth = LinearEyeDepth(rawDepth, _ZBufferParams);
    if (unity_OrthoParams.w > 0.5)
    {
        #if UNITY_REVERSED_Z
        rawDepth = 1.0 - rawDepth;
        #endif
        sceneDepth = lerp(_ProjectionParams.y, _ProjectionParams.z, rawDepth);
    }
    return saturate((sceneDepth - eyeDepth) / fadeDistance);
}

float VfxSpark(float2 grid, float time, float threshold, float stretch)
{
    float2 cell = floor(grid);
    float seed = VfxHash(cell + 19.8);
    float2 center = 0.25 + 0.5 * float2(VfxHash(cell), VfxHash(cell + 11.6));
    float distanceToSpark = length((frac(grid) - center) * float2(1.0, stretch));
    float flicker = 0.32 + 0.68 * pow(saturate(0.5 + 0.5 * sin(time * 17.0 + seed * 67.0)), 2.0);
    return (1.0 - smoothstep(0.04, 0.15, distanceToSpark)) * step(threshold, seed) * flicker;
}
#endif

#endif
