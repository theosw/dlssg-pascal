// SPDX-License-Identifier: LicenseRef-TRP-GPL-3.0-with-exceptions
#include "runtime.hpp"
#include "FrameGen/DlssgPascalCandidate.h"
#include <fstream>
#include <iterator>

namespace dlssg_pascal {
PackInspection inspect_pack(const std::filesystem::path& path) {
    using namespace TheosRenderPipeline::DlssgPascal;
    try {
        constexpr std::string_view c10 = "E959CAE6E24E5F980721EAFA78CD70873BA9670092CC4AF6FCA079B898AD768A";
        constexpr std::string_view c15 = "621DA600DE2421BA6A23C7F5365346768599A8D37992105E78A2CDD8741506F3";
        const auto size = std::filesystem::file_size(path);
        Require(size >= 48 && size <= 32 * 1024 * 1024, "pack file size");
        std::ifstream stream(path, std::ios::binary);
        Require(bool(stream), "cannot read pack");
        std::vector<unsigned char> bytes{std::istreambuf_iterator<char>(stream), {}};
        Require(bytes.size() == size && !stream.bad(), "pack read failed");
        const auto hash = Sha256(bytes);
        constexpr char hex[] = "0123456789ABCDEF";
        std::string identity;
        for (const auto byte : hash) {
            identity += hex[byte >> 4];
            identity += hex[byte & 15];
        }
        Require(identity == c10 || identity == c15, "unknown full-pack identity");
        auto candidate = ReadCandidate(bytes);
        return {true, 71, static_cast<unsigned>(candidate.rules.size()), {}};
    } catch (const std::exception& e) {
        return {false, 0, 0, e.what()};
    }
}
}
