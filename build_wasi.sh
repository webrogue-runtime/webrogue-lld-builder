cd "$(dirname "$0")"
set -ex


LLVM_DIR=llvm-project
git clone --single-branch --depth=1 https://github.com/webrogue-runtime/llvm-project.git -b webrogue-wasi-lld

SDK_MAJOR_VERSION=34
SDK_VERSION=$SDK_MAJOR_VERSION.0
SDK=x86_64-linux # arm64-linux x86_64-windows x86_64-macos arm64-macos
test -d wasi-sdk-$SDK_VERSION-$SDK || {
    curl -L https://github.com/WebAssembly/wasi-sdk/releases/download/wasi-sdk-$SDK_MAJOR_VERSION/wasi-sdk-$SDK_VERSION-$SDK.tar.gz | tar -xz
}
SDK_ROOT="$(pwd)/wasi-sdk-$SDK_VERSION-$SDK"

cmake \
    -S $LLVM_DIR/llvm \
    -B build_wasi \
    -G Ninja \
    --toolchain=$SDK_ROOT/share/cmake/wasi-sdk-p3.cmake \
    -DCMAKE_SYSROOT=$SDK_ROOT/share/wasi-sysroot/experimental-coop-threads \
    -DLLVM_ENABLE_PROJECTS=lld \
    -DBUILD_SHARED_LIBS=OFF \
    -DLLVM_ENABLE_LIBXML2=OFF \
    -DLLVM_ENABLE_ZLIB=OFF \
    -DLLVM_ENABLE_ZSTD=OFF \
    -DLLVM_TARGETS_TO_BUILD="" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_C_FLAGS="-D_WASI_EMULATED_SIGNAL -D_WASI_EMULATED_PROCESS_CLOCKS  -mllvm -wasm-enable-sjlj -mllvm -wasm-use-legacy-eh=false" \
    -DCMAKE_CXX_FLAGS="-D_WASI_EMULATED_SIGNAL -D_WASI_EMULATED_PROCESS_CLOCKS  -mllvm -wasm-enable-sjlj -mllvm -wasm-use-legacy-eh=false" \
    -DCMAKE_EXE_LINKER_FLAGS="-lsetjmp -lwasi-emulated-signal -lwasi-emulated-process-clocks"

cmake --build build_wasi --target lld

cp build_wasi/bin/lld lld.wasm