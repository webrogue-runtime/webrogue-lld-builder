cd "$(dirname "$0")"
set -ex


LLVM_DIR=llvm-project
if [ -d ../llvm-project ]; then
  LLVM_DIR=../llvm-project
fi
test -d $LLVM_DIR || git clone --single-branch --depth=1 https://github.com/webrogue-runtime/llvm-project.git -b webrogue-wasi-lld

SDK_MAJOR_VERSION=34
SDK_VERSION=$SDK_MAJOR_VERSION.0
HOST_TARGET=x86_64-linux # arm64-linux x86_64-windows x86_64-macos arm64-macos
SDK_ROOT="$(pwd)/wasi-sdk-$SDK_VERSION-$HOST_TARGET"
test -d $SDK_ROOT || {
    curl -L https://github.com/WebAssembly/wasi-sdk/releases/download/wasi-sdk-$SDK_MAJOR_VERSION/wasi-sdk-$SDK_VERSION-$HOST_TARGET.tar.gz | tar -xz
}

BINARYEN_VERSION=version_133
BINARYEN_ROOT="$(pwd)/binaryen-$BINARYEN_VERSION"
test -d $BINARYEN_ROOT || {
    curl -L https://github.com/WebAssembly/binaryen/releases/download/$BINARYEN_VERSION/binaryen-$BINARYEN_VERSION-$HOST_TARGET.tar.gz | tar -xz
}

WASM_TOOLS_VERSION=1.264.0
WASM_TOOLS_ROOT="$(pwd)/wasm-tools-$WASM_TOOLS_VERSION-$HOST_TARGET"
test -d $WASM_TOOLS_ROOT || {
    curl -L https://github.com/bytecodealliance/wasm-tools/releases/download/v$WASM_TOOLS_VERSION/wasm-tools-$WASM_TOOLS_VERSION-$HOST_TARGET.tar.gz | tar -xz
}

# 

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
    -DCMAKE_BUILD_TYPE=MinSizeRel \
    -DLLVM_ENABLE_LTO=OFF \
    -DCMAKE_C_FLAGS="-D_WASI_EMULATED_SIGNAL -D_WASI_EMULATED_PROCESS_CLOCKS  -mllvm -wasm-enable-sjlj -mllvm -wasm-use-legacy-eh=false" \
    -DCMAKE_CXX_FLAGS="-D_WASI_EMULATED_SIGNAL -D_WASI_EMULATED_PROCESS_CLOCKS  -mllvm -wasm-enable-sjlj -mllvm -wasm-use-legacy-eh=false" \
    -DCMAKE_EXE_LINKER_FLAGS="-lsetjmp -lwasi-emulated-signal -lwasi-emulated-process-clocks"

cmake --build build_wasi --target lld

$WASM_TOOLS_ROOT/wasm-tools component wit build_wasi/bin/lld -o interface.wit
$WASM_TOOLS_ROOT/wasm-tools component unbundle --module-dir . build_wasi/bin/lld -o component.wasm
$BINARYEN_ROOT/bin/wasm-opt unbundled-module0.wasm -o unbundled-module0-optimized.wasm -Oz --strip-debug
$WASM_TOOLS_ROOT/wasm-tools component embed interface.wit unbundled-module0-optimized.wasm -o lld_module.wasm
$WASM_TOOLS_ROOT/wasm-tools component new lld_module.wasm -o lld.wasm

# cp build_wasi/bin/lld lld.wasm
