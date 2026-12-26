# Experimental WSL2 iOS build

This branch is not a verified IPA builder. The existing macOS build remains the supported route. Do not redistribute Apple SDKs or runtime archives; obtain and use them only as permitted by their license.

## Stage 1: native Linux shader tools

Use an Ubuntu WSL2 checkout in the Linux filesystem, not /mnt/c or /mnt/d. Install the packages listed in .github/workflows/wsl-ios-host.yml. From the repository root:

    bash tools/fetch_build_deps.sh "$HOME/nebula-tools/deps" apple
    bash platform/wsl-ios/build.sh host

The four host tools should be Linux executables. The Apple CMake files already support embedding MSL source when xcrun cannot locate Metal. This fallback is not a guarantee of device compatibility.

## Stage 2: experimental cross compilation

Supply a compatible Linux LLVM 19+ toolchain with ld64.lld, an iPhoneOS SDK and iOS compiler runtime obtained and used under applicable license terms, and iOS ARM64 static libc++/libc++abi built from matching LLVM sources. The existing build_libcxx.sh accepts an explicit SDK path but its cross linker/configure behavior on Linux is untested. Install Rust and run rustup target add aarch64-apple-ios. Set IOS_SDK, IOS_RUNTIME and LLVM_ROOT to absolute paths. Run:

    bash platform/wsl-ios/build.sh cross

This attempts game and host binary builds only. CMake Apple platform detection, SDK stub compatibility, Rust native dependencies, linker flags, compiler runtime, and PGO remain to be validated. No Apple tools are downloaded by the driver.

## Stage 3: not implemented

Framework install names, bundle layout, Info.plist, asset catalog (actool), notices, privacy manifest, and nested signing must be handled before producing an installable IPA. The existing iOS script relies on macOS-only utilities. Sideloading also requires compatible provisioning and entitlements, including evaluating Extended Virtual Addressing for the large game.pak mapping. No IPA or device test has been completed.

The manual Ubuntu workflow validates stage 1 only; it may need to be present on the default branch to be dispatchable via GitHub. No merge into main is required for local WSL testing.
