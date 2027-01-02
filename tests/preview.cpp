#include "PreviewSize.hpp"
#include <cassert>

int main() {
    using Hyprexpo::Capture::previewSize;
    assert(previewSize(1920,1080,3,3) == std::make_pair(960,540));
    assert(previewSize(3840,2160,3,3) == std::make_pair(1920,1080));
    assert(previewSize(1920,1080,1,1) == std::make_pair(1920,1080));
    assert(previewSize(1366,768,3,3) == std::make_pair(683,384));
    assert(previewSize(1920,1080,4,3) == std::make_pair(720,405));
}
