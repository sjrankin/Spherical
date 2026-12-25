#include <metal_stdlib>
using namespace metal;

// These layouts match ShotUniforms and StripUniforms in Swift.
struct ShotUniforms {
    float3x3 cameraFromPanorama;
    float4 intrinsics; // fx, fy, cx, cy
    float2 imageSize;
    float4 gain;
    float4 falloff2;
    float4 falloff4;
};

struct StripUniforms {
    uint outputWidth;
    uint outputHeight;
    uint originY;
};

// Adds one photo to the running sums for a strip of the panorama.
//
// The seam masks say which photo supplies each part of the panorama. Broad
// color (the blurred photo) crosses over more gradually than fine detail, to
// soften what exposure differences remain.
kernel void accumulateShot(
    texture2d<float> sharp [[texture(0)]],
    texture2d<float> blurred [[texture(1)]],
    texture2d<float> broadMask [[texture(2)]],
    texture2d<float> detailMask [[texture(3)]],
    constant ShotUniforms &shot [[buffer(0)]],
    constant StripUniforms &strip [[buffer(1)]],
    device float4 *colorSum [[buffer(2)]],
    device float4 *detailSum [[buffer(3)]],
    uint2 position [[thread_position_in_grid]])
{
    float longitude = (float(position.x) + 0.5) / float(strip.outputWidth)
        * 2.0 * M_PI_F - M_PI_F;
    float latitude = M_PI_2_F
        - (float(position.y + strip.originY) + 0.5)
        / float(strip.outputHeight) * M_PI_F;
    float3 direction = float3(cos(latitude) * sin(longitude),
                              sin(latitude),
                              -cos(latitude) * cos(longitude));
    float3 local = shot.cameraFromPanorama * direction;
    if (local.z >= 0.0) { return; }

    float2 pixel = float2(
        shot.intrinsics.z + shot.intrinsics.x * local.x / -local.z,
        shot.intrinsics.w - shot.intrinsics.y * local.y / -local.z);
    if (any(pixel < 0.0) || any(pixel > shot.imageSize)) { return; }

    constexpr sampler linear(filter::linear, address::clamp_to_edge,
                             coord::normalized);
    float2 coordinate = pixel / shot.imageSize;
    float3 color = sharp.sample(linear, coordinate).rgb;
    float3 broad = blurred.sample(linear, coordinate).rgb;

    // Even out exposure and darkening toward the corners.
    float2 offset = pixel - shot.intrinsics.zw;
    float2 halfSize = shot.imageSize * 0.5;
    float radius = dot(offset, offset) / dot(halfSize, halfSize);
    float3 correction = exp(-(shot.gain.rgb + shot.falloff2.rgb * radius
                              + shot.falloff4.rgb * radius * radius));
    color *= correction;
    broad *= correction;

    float2 edge = min(coordinate, 1.0 - coordinate) * 2.0;
    float centrality = max(edge.x * edge.y, 0.0);

    constexpr sampler canvas(filter::linear, coord::normalized,
                             s_address::repeat, t_address::clamp_to_edge);
    float2 place = float2(
        (float(position.x) + 0.5) / float(strip.outputWidth),
        (float(position.y + strip.originY) + 0.5)
        / float(strip.outputHeight));
    // The small extra term covers pixels that no mask quite reaches.
    float spare = 1e-4 * centrality * centrality + 1e-8;
    float broadWeight = broadMask.sample(canvas, place).r + spare;
    float detailWeight = detailMask.sample(canvas, place).r + spare;

    uint index = position.y * strip.outputWidth + position.x;
    colorSum[index] += float4(broad, 1.0) * broadWeight;
    detailSum[index] += float4(color - broad, 1.0) * detailWeight;
}

kernel void resolveStrip(
    constant StripUniforms &strip [[buffer(1)]],
    device const float4 *colorSum [[buffer(2)]],
    device const float4 *detailSum [[buffer(3)]],
    device uchar4 *output [[buffer(4)]],
    uint2 position [[thread_position_in_grid]])
{
    uint index = position.y * strip.outputWidth + position.x;
    float4 color = colorSum[index];
    if (color.w <= 0.0) {
        output[index] = uchar4(0);
        return;
    }
    float3 result = color.rgb / color.w
        + detailSum[index].rgb / detailSum[index].w;
    output[index] = uchar4(uchar3(round(saturate(result) * 255.0)), 255);
}
