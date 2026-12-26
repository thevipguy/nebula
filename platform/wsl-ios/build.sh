#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
# Experimental, not a verified IPA builder. Run with bash on WSL2.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
mode=${1:-host}
work=${NEBULA_WORK:-"$HOME/nebula-wsl-work"}
tools=${NEBULA_TOOLS:-"$HOME/nebula-tools"}
jobs=${JOBS:-4}
die() { echo "BLOCKED: $*" >&2; exit 2; }
[[ $(uname -s) == Linux ]] || die "Use Linux or WSL2"
for cmd in cmake ninja python3 git; do command -v "$cmd" >/dev/null || die "Missing $cmd"; done
case "$mode" in
host)
    [[ -d "$tools/deps/SPIRV-Cross-vulkan-sdk-1.4.350.1" ]] || die "Run bash tools/fetch_build_deps.sh \"$tools/deps\" apple from the repo"
    cmake -S "$root/platform/wsl-ios" -B "$work/host" -G Ninja -DCMAKE_BUILD_TYPE=Release "-DNEBULA_DEPS=$tools/deps"
    cmake --build "$work/host" --target wsl_shader_tools --parallel "$jobs"
    for tool in galaxy_native_spirv galaxy_utility_spirv programs_msl utility_msl; do
        [[ -x "$work/host/host-tools/$tool" ]] || die "Missing $tool"
    done
    echo "Host tools built; no iOS app yet."
    ;;
cross)
    : "${IOS_SDK:?Set IOS_SDK to a lawfully available iPhoneOS SDK directory}"
    : "${IOS_RUNTIME:?Set IOS_RUNTIME to the iOS ARM64 compiler runtime archive}"
    llvm=${LLVM_ROOT:-"$tools/toolchain/llvm"}
    [[ -d "$IOS_SDK/System/Library/Frameworks/UIKit.framework" ]] || die "Invalid iPhoneOS SDK"
    [[ -f "$IOS_RUNTIME" ]] || die "Missing compiler runtime archive"
    for cmd in clang clang++ ld64.lld llvm-ar llvm-ranlib; do [[ -x "$llvm/bin/$cmd" ]] || die "Missing $llvm/bin/$cmd"; done
    command -v cargo >/dev/null || die "Install Rust and its aarch64-apple-ios target"
    for tool in galaxy_native_spirv galaxy_utility_spirv programs_msl utility_msl; do
        [[ -x "$work/host/host-tools/$tool" ]] || die "Run host mode first"
    done
    [[ -f "$tools/toolchain/libcxx/ios-arm64/lib/libc++.a" ]] || die "Build iOS libc++ using platform/apple/build_libcxx.sh with the explicit SDK and a compatible cross linker"
    export SDKROOT="$IOS_SDK" IPHONEOS_DEPLOYMENT_TARGET=16.0
    export CARGO_TARGET_AARCH64_APPLE_IOS_LINKER="$llvm/bin/clang"
    export CARGO_TARGET_AARCH64_APPLE_IOS_RUSTFLAGS="-C link-arg=-fuse-ld=lld"
    export CC_aarch64_apple_ios="$llvm/bin/clang" AR_aarch64_apple_ios="$llvm/bin/llvm-ar"
    common=(-G Ninja -DCMAKE_BUILD_TYPE=Release "-DCMAKE_TOOLCHAIN_FILE=$root/platform/apple/toolchain.cmake"
        "-DNEBULA_APPLE_LLVM=$llvm" "-DNEBULA_APPLE_LIBCXX=$tools/toolchain/libcxx"
        -DNEBULA_APPLE_PLATFORM=ios -DNEBULA_APPLE_ARCH=arm64 "-DNEBULA_APPLE_SDK=$IOS_SDK"
        "-DNEBULA_APPLE_RUNTIME=$IOS_RUNTIME" -DCMAKE_EXE_LINKER_FLAGS=-fuse-ld=lld
        -DCMAKE_SHARED_LINKER_FLAGS=-fuse-ld=lld -DCMAKE_MODULE_LINKER_FLAGS=-fuse-ld=lld)
    cmake -S "$root/native" -B "$work/ios-game" "${common[@]}" -DNEBULA_PGO=ON
    cmake --build "$work/ios-game" --target smg_game smg_game_plain --parallel "$jobs"
    cmake -S "$root/platform/apple" -B "$work/ios-host" "${common[@]}" "-DNEBULA_DEPS=$tools/deps" "-DNEBULA_HOST_TOOLS=$work/host/host-tools"
    cmake --build "$work/ios-host" --target nebula_metal --parallel "$jobs"
    echo "Experimental binaries built. Packaging, assets, framework install names and signing remain unverified."
    ;;
*) die "Usage: bash platform/wsl-ios/build.sh host|cross";;
esac
