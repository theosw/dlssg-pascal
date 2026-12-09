// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#pragma once
#include <filesystem>
#include <string>

namespace dlssg_pascal {
// CPU-only identity, compiled ABI and launch-bound inspection. No DLL loading.
struct PackInspection {
    bool accepted{};
    unsigned programs{}, descriptors{};
    std::string reason;
};
PackInspection inspect_pack(const std::filesystem::path& path);
}
