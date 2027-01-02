#pragma once
#include <algorithm>
#include <cmath>
#include <utility>

namespace Hyprexpo::Capture {
// Keep the source aspect ratio: Hyprland discards a mismatched capture box.
inline std::pair<int, int> previewSize(int width, int height, int cols, int rows) {
    const double scale = std::min(1.0, 1.5 / std::max({1, cols, rows}));
    const int w = std::lround(width * scale);
    const int h = std::lround(height * scale);
    if (w < 16 || h < 16 || std::abs(double(w) / h - double(width) / height) >= .009)
        return {width, height};
    return {w, h};
}
}
