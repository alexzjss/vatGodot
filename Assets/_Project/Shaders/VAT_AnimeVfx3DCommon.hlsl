#ifndef VAT_ANIME_VFX_3D_COMMON_INCLUDED
#define VAT_ANIME_VFX_3D_COMMON_INCLUDED

#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
#include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/DeclareDepthTexture.hlsl"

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
    float3 positionWS : TEXCOORD0;
    float3 normalWS : TEXCOORD1;
    float2 uv : TEXCOORD2;
    half4 color : COLOR;
    UNITY_VERTEX_OUTPUT_STEREO
};

VfxVaryings VfxVertex(VfxAttributes input)
{
    VfxVaryings output = (VfxVaryings)0;
    UNITY_SETUP_INSTANCE_ID(input);
    UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);
    output.positionWS = TransformObjectToWorld(input.positionOS.xyz);
    output.positionCS = TransformWorldToHClip(output.positionWS);
    output.normalWS = TransformObjectToWorldNormal(input.normalOS);
    output.uv = input.uv;
    output.color = input.color;
    return output;
}

float VfxDepthFade(VfxVaryings input, float distance)
{
    if (distance <= 0.0) return 1.0;
    float depth = SampleSceneDepth(GetNormalizedScreenSpaceUV(input.positionCS));
    float sceneEye = unity_OrthoParams.w > 0.5
        ? LinearDepthToEyeDepth(depth)
        : LinearEyeDepth(depth, _ZBufferParams);
    float effectEye = -TransformWorldToView(input.positionWS).z;
    return saturate((sceneEye - effectEye) / distance);
}

float VfxHash(float2 cell)
{
    return frac(sin(dot(cell, float2(127.1, 311.7))) * 43758.5453);
}

float VfxNoise(float2 uv)
{
    float2 cell = floor(uv);
    float2 f = frac(uv);
    f = f * f * (3.0 - 2.0 * f);
    return lerp(lerp(VfxHash(cell), VfxHash(cell + float2(1, 0)), f.x),
                lerp(VfxHash(cell + float2(0, 1)), VfxHash(cell + 1.0), f.x), f.y);
}

float VfxFacing(VfxVaryings input)
{
    return saturate(abs(dot(SafeNormalize(input.normalWS), GetWorldSpaceNormalizeViewDir(input.positionWS))));
}

#endif
