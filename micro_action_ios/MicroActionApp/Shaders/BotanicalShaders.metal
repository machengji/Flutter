#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>

using namespace metal;

/// 零纹理四世界观实时环境光影着色器（仅绑定于顶部画卷光影层，按 4 场景模式响应陀螺仪 lightVector 与时段色温）
/// sceneMode: 0 = Plans(晨风柔金光束), 1 = Habits(窗台青瓷百叶柔光), 2 = Anchors(暖陶拱窗斜阳), 3 = Insights(暮靛淡月清辉)
[[ stitchable ]] half4 editorialAmbientLight(
    float2 position,
    SwiftUI::Layer layer,
    float2 viewSize,
    float2 lightVector,
    float periodBlend,
    float sceneMode,
    float isDark,
    float2 moonUV
) {
    half4 color = layer.sample(position);
    if (color.a <= half(0.001)) {
        return color;
    }

    float2 safeSize = max(viewSize, float2(1.0f, 1.0f));
    float2 uv = clamp(position / safeSize, float2(0.0f), float2(1.0f));

    // 左 48% 温柔衰减，确保主标题文字区始终清透不刺眼
    float rightFocus = smoothstep(0.24f, 0.84f, uv.x);
    float lightAmt = 0.0f;
    half3 tint = half3(1.00h, 0.96h, 0.86h);

    if (sceneMode < 0.5f) {
        // Plans：晨风草坡斜向柔金光束
        float axis = uv.x * 0.76f - uv.y * 0.44f + lightVector.x * 0.14f - lightVector.y * 0.08f;
        float b1 = exp(-pow((axis - 0.56f) / 0.20f, 2.0f));
        float b2 = exp(-pow((axis - 0.80f) / 0.15f, 2.0f)) * 0.55f;
        lightAmt = (b1 + b2) * rightFocus * (isDark > 0.5f ? 0.075f : 0.068f);

        half3 mTint = half3(1.00h, 0.98h, 0.90h);
        half3 nTint = half3(1.00h, 0.95h, 0.82h);
        half3 dTint = half3(0.98h, 0.80h, 0.62h);
        tint = periodBlend <= 1.0f
            ? mix(mTint, nTint, half(clamp(periodBlend, 0.0f, 1.0f)))
            : mix(nTint, dTint, half(clamp(periodBlend - 1.0f, 0.0f, 1.0f)));
    } else if (sceneMode < 1.5f) {
        // Habits：晨光/月华细竹柔光晕（无生硬百叶窗斜纹，随陀螺仪柔和流动）
        float beamAxis = uv.x * 0.68f - uv.y * 0.42f + lightVector.x * 0.14f - lightVector.y * 0.09f;
        float mainHaze = exp(-pow((beamAxis - 0.54f) / 0.24f, 2.0f));
        float sideMist = exp(-pow((beamAxis - 0.78f) / 0.18f, 2.0f)) * 0.48f;
        float bambooSway = 0.85f + 0.15f * sin((uv.x * 5.2f + uv.y * 2.4f) + lightVector.x * 1.4f);
        float canopyMask = smoothstep(0.28f, 0.78f, uv.x) * smoothstep(0.04f, 0.22f, uv.y) * smoothstep(0.98f, 0.72f, uv.y);
        lightAmt = (mainHaze + sideMist) * bambooSway * canopyMask * (isDark > 0.5f ? 0.088f : 0.062f);
        tint = isDark > 0.5f ? half3(0.74h, 0.94h, 0.88h) : half3(0.96h, 1.00h, 0.96h);
    } else if (sceneMode < 2.5f) {
        // Anchors：暖陶拱窗斜射琥珀光柱
        float beamAxis = uv.x * 0.64f + uv.y * 0.58f - lightVector.x * 0.16f + lightVector.y * 0.10f;
        float shaft = exp(-pow((beamAxis - 0.82f) / 0.21f, 2.0f));
        float archFocus = smoothstep(0.28f, 0.86f, uv.x);
        lightAmt = shaft * archFocus * (isDark > 0.5f ? 0.105f : 0.075f);
        tint = isDark > 0.5f ? half3(0.98h, 0.78h, 0.54h) : half3(1.00h, 0.90h, 0.74h);
    } else {
        // Insights：暮靛苍穹弯月清辉柔晕（锚定投影后的真实弯月 UV，随陀螺仪产生天球微偏）
        float2 moonCenter = moonUV + float2(lightVector.x * 0.045f, lightVector.y * 0.038f);
        float2 d = (uv - moonCenter) * float2(safeSize.x / safeSize.y, 1.0f);
        float r = length(d);
        float halo = exp(-pow(r / 0.34f, 2.0f));
        lightAmt = halo * (isDark > 0.5f ? 0.115f : 0.062f);
        tint = isDark > 0.5f ? half3(0.86h, 0.88h, 0.98h) : half3(0.96h, 0.97h, 1.00h);
    }

    half3 litRgb = color.rgb + tint * half(lightAmt) * color.a;
    color.rgb = min(litRgb, half3(color.a));
    return color;
}

/// 纸艺与手工暖陶火漆器物表面的微倾丝缎釉光（随陀螺仪倾斜柔和滑过暖调丝缎高光）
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

    // 随手机倾斜平滑移动的纸面/釉面斜向柔光带
    float sheenCenter = 0.48f + tilt.x * 0.28f - tilt.y * 0.18f;
    float diag = uv.x * 0.72f + uv.y * 0.28f;
    float sheen = exp(-pow((diag - sheenCenter) / 0.21f, 2.0f));

    // 边缘一缕微弱镜面折射反光
    float rim = exp(-pow((diag - (sheenCenter + 0.24f)) / 0.09f, 2.0f)) * 0.35f;

    half3 warmLight = half3(1.00h, 0.98h, 0.93h);
    color.rgb = min(color.rgb + warmLight * half((sheen + rim) * 0.052f) * color.a, half3(color.a));
    return color;
}

/// 精装手帐收藏卡 2.0：陀螺仪驱动箔金折射扫光 + 落印水彩暖金晕染（仅用于 allowsHitTesting(false) 纯背景层）
[[ stitchable ]] half4 waxFoilShimmer(
    float2 position,
    SwiftUI::Layer layer,
    float2 viewSize,
    float phase,
    float bloomStrength,
    float isDarkCard,
    float2 tilt
) {
    half4 color = layer.sample(position);
    if (color.a <= half(0.001)) {
        return color;
    }

    float2 safeSize = max(viewSize, float2(1.0f, 1.0f));
    float2 uv = position / safeSize;

    // 1. 自动流转 + 陀螺仪倾角联动的双层金属箔折射扫光
    float diag = uv.x * 0.68f + uv.y * 0.32f;
    float autoSweep = fmod(phase * 0.14f, 1.8f) - 0.4f;
    float autoBand = exp(-pow((diag - autoSweep) / 0.15f, 2.0f)) * 0.45f;

    float tiltCenter = 0.50f + tilt.x * 0.34f - tilt.y * 0.22f;
    float tiltBand = exp(-pow((diag - tiltCenter) / 0.13f, 2.0f));
    float tiltEdge = exp(-pow((diag - (tiltCenter + 0.16f)) / 0.06f, 2.0f)) * 0.42f;
    float tiltMag = clamp(length(tilt) * 1.15f + 0.22f, 0.22f, 1.0f);

    float foilBand = autoBand + (tiltBand + tiltEdge) * tiltMag;

    // 2. 落印瞬间由下方火漆槽扩散的水彩暖金墨晕
    float2 stampCenter = float2(0.5f, 0.78f);
    float dist = length((uv - stampCenter) * float2(1.0f, safeSize.y / safeSize.x));
    float bloom = exp(-pow(dist / 0.42f, 2.0f)) * clamp(bloomStrength, 0.0f, 1.0f);

    half3 foilTint = isDarkCard > 0.5f ? half3(0.96h, 0.86h, 0.62h) : half3(0.99h, 0.91h, 0.71h);
    float gain = (foilBand * (isDarkCard > 0.5f ? 0.062f : 0.048f)) + (bloom * (isDarkCard > 0.5f ? 0.14f : 0.10f));
    color.rgb = min(color.rgb + foilTint * half(gain) * color.a, half3(color.a));
    return color;
}

/// 活态小圆雀 Live2D 局部柔性骨骼形变 + 程序化自然轻眨眼（配合 SwiftUI distortionEffect 使用）
/// - 双爪底部（ny > 0.84）锚定权重严格为 0，稳稳贴地绝不飘脚
/// - 头顶与嫩芽单叶（ny < 0.34）随时间与陀螺仪惯性 swayImpulse 做二次延迟柔韧摇摆
/// - 两翼外侧做连续柔和扑扇微波，肚皮随呼吸微鼓
/// - 睁眼帧（blinkAmp > 0）对精确双瞳 UV 做柔和眼睑闭合压扁，呈现自然轻眨眼
[[ stitchable ]] float2 livingBirdLive2DSway(
    float2 position,
    float2 viewSize,
    float time,
    float2 swayImpulse,
    float breathAmp,
    float wingFlapAmp,
    float headNod,
    float blinkAmp,
    float4 eyeCenters
) {
    float2 safeSize = max(viewSize, float2(1.0f, 1.0f));
    float2 uv = position / safeSize;

    // 1. 脚底接地锚定遮罩：ny > 0.84 恒为 0，向上平滑过渡到 1
    float groundAnchor = smoothstep(0.84f, 0.68f, uv.y);

    // 2. 头顶单叶与小脑袋柔韧二次延迟摇摆
    float topWeight = smoothstep(0.42f, 0.07f, uv.y);
    float leafTipWeight = smoothstep(0.24f, 0.04f, uv.y);
    float windWave = sin(time * 2.15f) * 0.45f + sin(time * 3.40f + 0.9f) * 0.22f;
    float leafSwayX = (windWave * 1.45f + swayImpulse.x * 5.2f) * topWeight * (safeSize.x / 100.0f);
    float leafTipExtra = (sin(time * 2.15f - 0.55f) * 1.1f + swayImpulse.x * 3.4f) * leafTipWeight * (safeSize.x / 100.0f);

    // 3. 躯干体积守恒柔和呼吸微鼓（中心点约 (0.5, 0.58)）
    float breathWave = sin(time * 2.4f) * breathAmp;
    float torsoMask = smoothstep(0.84f, 0.64f, uv.y) * smoothstep(0.22f, 0.44f, uv.y);
    float dxCenter = uv.x - 0.5f;
    float dyCenter = uv.y - 0.58f;
    float breathX = -dxCenter * breathWave * 4.5f * torsoMask * (safeSize.x / 100.0f);
    float breathY = dyCenter * breathWave * 3.8f * torsoMask * (safeSize.y / 100.0f);

    // 4. 两翼外侧柔韧扑扇微波
    float sideMask = smoothstep(0.22f, 0.44f, abs(dxCenter)) * smoothstep(0.80f, 0.62f, uv.y) * smoothstep(0.26f, 0.44f, uv.y);
    float wingWave = sin(time * 7.8f + abs(dxCenter) * 4.0f) * wingFlapAmp;
    float wingY = wingWave * 4.6f * sideMask * (safeSize.y / 100.0f);
    float wingX = -sign(dxCenter) * abs(wingWave) * 1.4f * sideMask * (safeSize.x / 100.0f);

    // 5. 柔和点头与陀螺仪纵向惯性
    float headMask = smoothstep(0.56f, 0.20f, uv.y);
    float nodY = (headNod * 2.6f + swayImpulse.y * 2.2f) * headMask * (safeSize.y / 100.0f);

    float2 offset = float2(leafSwayX + leafTipExtra + breathX + wingX, breathY + wingY + nodY) * groundAnchor;
    float2 samplePos = position - offset;

    // 6. 程序化自然轻眨眼（仅睁眼圆瞳帧启用，基于骨骼形变后的局部眼区做柔和眼睑闭合）
    float b = clamp(blinkAmp, 0.0f, 1.0f);
    if (b > 0.001f) {
        float2 sUV = samplePos / safeSize;
        float2 eyeRadius = float2(0.044f, 0.048f);

        float2 dL = (sUV - eyeCenters.xy) / eyeRadius;
        float wL = exp(-dot(dL, dL) * 1.45f);
        float shiftL = (sUV.y - eyeCenters.y) * (b * 2.15f) * wL * safeSize.y;

        float2 dR = (sUV - eyeCenters.zw) / eyeRadius;
        float wR = exp(-dot(dR, dR) * 1.45f);
        float shiftR = (sUV.y - eyeCenters.w) * (b * 2.15f) * wR * safeSize.y;

        samplePos.y += (shiftL + shiftR);
    }

    return samplePos;
}
