#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>

using namespace metal;

/// 博物微距横幅：单图深度图视差 + 实时早午晚日光斜射光影（仅传入 1 张灰度深度图纹理）
[[ stitchable ]] half4 spatialDepthParallaxAndLight(
    float2 position,
    SwiftUI::Layer layer,
    float2 viewSize,
    float2 tilt,
    float periodBlend,
    float lightPhase,
    texture2d<half> depthMap
) {
    float2 safeSize = max(viewSize, float2(1.0f, 1.0f));
    float2 uv = clamp(position / safeSize, float2(0.002f), float2(0.998f));

    constexpr sampler depthSampler(address::clamp_to_edge, filter::linear);
    half depthVal = depthMap.sample(depthSampler, uv).r;

    // 边缘柔和衰减，防止四边视差移动产生拉伸撕裂
    float edgeFadeX = smoothstep(0.0f, 16.0f, position.x) * smoothstep(0.0f, 16.0f, safeSize.x - position.x);
    float edgeFadeY = smoothstep(0.0f, 12.0f, position.y) * smoothstep(0.0f, 12.0f, safeSize.y - position.y);
    float edgeMask = edgeFadeX * edgeFadeY;

    // 近景（depth 大）相对前景正向位移，远景（depth 小）轻微反向位移
    float depthCentered = float(depthVal) - 0.35f;
    float2 parallaxShift = tilt * float2(7.5f, 4.5f) * depthCentered * edgeMask;
    float2 samplePos = clamp(position - parallaxShift, float2(0.5f), safeSize - float2(0.5f));

    half4 color = layer.sample(samplePos);
    if (color.a <= half(0.001)) {
        return color;
    }

    // 实时日光光束斜扫：右侧景物区域接收轻柔斜射日光变化
    float sunAxis = uv.x * 0.78f - uv.y * 0.42f + (tilt.x * 0.08f) + sin(lightPhase) * 0.04f;
    float beam1 = exp(-pow((sunAxis - 0.56f) / 0.19f, 2.0f));
    float beam2 = exp(-pow((sunAxis - 0.78f) / 0.14f, 2.0f)) * 0.55f;
    float sunStrength = (beam1 + beam2) * smoothstep(0.26f, 0.85f, uv.x);

    // 根据时段平滑混合晨光清金 / 午后暖阳 / 暮色微琥珀
    half3 morningTint = half3(1.00h, 0.98h, 0.90h);
    half3 noonTint    = half3(1.00h, 0.95h, 0.84h);
    half3 eveningTint = half3(0.96h, 0.82h, 0.64h);

    half3 tint = morningTint;
    float tintGain = 0.065f;
    if (periodBlend <= 1.0f) {
        tint = mix(morningTint, noonTint, half(clamp(periodBlend, 0.0f, 1.0f)));
        tintGain = mix(0.065f, 0.082f, clamp(periodBlend, 0.0f, 1.0f));
    } else {
        tint = mix(noonTint, eveningTint, half(clamp(periodBlend - 1.0f, 0.0f, 1.0f)));
        tintGain = mix(0.082f, 0.045f, clamp(periodBlend - 1.0f, 0.0f, 1.0f));
    }

    half3 litRgb = color.rgb + tint * half(sunStrength * tintGain) * color.a;
    color.rgb = min(litRgb, half3(color.a));
    return color;
}

/// 纸艺与火漆器物表面的微倾丝缎光感（随手势倾斜柔和滑过暖调丝缎高光）
[[ stitchable ]] half4 tactilePaperSheen(
    float2 position,
    SwiftUI::Layer layer,
    float2 viewSize,
    float2 tilt
) {
    half4 color = layer.sample(position);
    if (color.a <= half(0.001)) {
        return color;
    }

    float2 safeSize = max(viewSize, float2(1.0f, 1.0f));
    float2 uv = position / safeSize;

    // 随手机倾斜平滑移动的纸面斜向柔光带
    float sheenCenter = 0.48f + tilt.x * 0.24f - tilt.y * 0.14f;
    float diag = uv.x * 0.72f + uv.y * 0.28f;
    float sheen = exp(-pow((diag - sheenCenter) / 0.22f, 2.0f));

    half3 warmLight = half3(1.0h, 0.985h, 0.94h);
    color.rgb = min(color.rgb + warmLight * half(sheen * 0.045f) * color.a, half3(color.a));
    return color;
}

/// 精装手帐收藏卡 2.0：纸面箔金微光与水彩暖晕（仅用于 allowsHitTesting(false) 纯背景层）
[[ stitchable ]] half4 waxFoilShimmer(
    float2 position,
    SwiftUI::Layer layer,
    float2 viewSize,
    float phase,
    float bloomStrength,
    float isDarkCard
) {
    half4 color = layer.sample(position);
    if (color.a <= half(0.001)) {
        return color;
    }

    float2 safeSize = max(viewSize, float2(1.0f, 1.0f));
    float2 uv = position / safeSize;

    // 斜向轻柔箔金扫光
    float diag = uv.x * 0.68f + uv.y * 0.32f;
    float sweep = fmod(phase * 0.16f, 1.6f) - 0.3f;
    float foilBand = exp(-pow((diag - sweep) / 0.14f, 2.0f));

    // 落印瞬间由中心下方扩散的水彩暖金墨晕
    float2 stampCenter = float2(0.5f, 0.78f);
    float dist = length((uv - stampCenter) * float2(1.0f, safeSize.y / safeSize.x));
    float bloom = exp(-pow(dist / 0.42f, 2.0f)) * clamp(bloomStrength, 0.0f, 1.0f);

    half3 foilTint = isDarkCard > 0.5f ? half3(0.95h, 0.85h, 0.62h) : half3(0.98h, 0.91h, 0.72h);
    float gain = (foilBand * (isDarkCard > 0.5f ? 0.055f : 0.042f)) + (bloom * (isDarkCard > 0.5f ? 0.13f : 0.095f));
    color.rgb = min(color.rgb + foilTint * half(gain) * color.a, half3(color.a));
    return color;
}
