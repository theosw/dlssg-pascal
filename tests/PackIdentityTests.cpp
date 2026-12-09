// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include "runtime.hpp"
#include <fstream>
#include <vector>
#include <iterator>
#include <string_view>
#include <cstdio>

int wmain(int argc, wchar_t** argv) {
    if (argc < 2 || argc > 3) return 2;
    const auto input = std::filesystem::path(argv[1]);
    const auto accepted = dlssg_pascal::inspect_pack(input);
    const std::wstring_view target = argc == 3 ? argv[2] : L"";
    if (!target.empty() && target != L"c10" && target != L"c15") return 2;
    const bool validCount = (target != L"c15" && accepted.descriptors == 128)
                         || (target != L"c10" && accepted.descriptors == 130);
    if (!accepted.accepted || accepted.programs != 71 || !validCount) {
        std::fprintf(stderr, "FAIL: %s\n", accepted.reason.c_str()); return 1;
    }
    std::ifstream stream(input, std::ios::binary);
    std::vector<char> data{std::istreambuf_iterator<char>(stream), {}};
    if (data.empty() || stream.bad()) return 1;
    const auto temp = std::filesystem::current_path()/(accepted.descriptors == 130 ? "identity-c15.tmp" : "identity-c10.tmp");
    auto refused = [&](size_t length, std::string_view reason) {
        std::ofstream out(temp, std::ios::binary);
        out.write(data.data(), length);
        out.close();
        if (!out) return false;
        const auto result = dlssg_pascal::inspect_pack(temp);
        return !result.accepted && result.reason == reason;
    };
    data.back() ^= 1;
    const bool tamperRefused = refused(data.size(), "unknown full-pack identity");
    const bool truncationRefused = refused(47, "pack file size");
    std::filesystem::remove(temp);
    if (!tamperRefused || !truncationRefused) return 1;
    std::puts("PASS: pinned pack identity/compiled ABI; tampered/truncated copies refused");
    return 0;
}
