#!/bin/bash

# Stop at any error, show all commands
set -exuo pipefail

TOOLCHAIN_PATH=/opt/clang
mkdir -p ${TOOLCHAIN_PATH}

# Download static-clang
DEFAULT_ARCH="$(uname -m)"
if [ "${STATIC_CLANG_ARCH:-}" == "" ]; then
	STATIC_CLANG_ARCH="${RUNNER_ARCH:-${DEFAULT_ARCH}}"
fi
case "${STATIC_CLANG_ARCH}" in
	ARM64|aarch64|arm64|arm64/*) GO_ARCH=arm64;;
	ARM|armv7l|armv8l|arm|arm/v7) GO_ARCH=arm;;  # assume arm/v7 for arm
	X64|x86_64|amd64|amd64/*) GO_ARCH=amd64;;
	X86|i686|386) GO_ARCH=386;;
	loongarch64) GO_ARCH=loong64;;
	ppc64le) GO_ARCH=ppc64le;;
	riscv64) GO_ARCH=riscv64;;
	s390x) GO_ARCH=s390x;;
	*) echo "No static-clang toolchain for ${CLANG_ARCH}">2; exit 1;;
esac
STATIC_CLANG_FILENAME="llvm-toolchain-minimal-23.1.2-linux-${GO_ARCH}-musl.tar.zst"

STATIC_CLANG_URL="https://github.com/loong64/hermetic-llvm/releases/download/llvm-23.1.2-3/${STATIC_CLANG_FILENAME}"
pushd /tmp
cat<<'EOF' | grep "${STATIC_CLANG_FILENAME}" > "${STATIC_CLANG_FILENAME}.sha256"
42586abde5e6477c57b622d3328c8501f33c2d1bcbba46dd1e85038d51ddf916  llvm-toolchain-minimal-23.1.2-darwin-amd64.tar.zst
7d050e5b2aa8169d3dbfcd4f088eb688fb0b9f3c448371c05bf33000a2cac712  llvm-toolchain-minimal-23.1.2-darwin-arm64.tar.zst
78165dfbca7d2a4c91e0de8ccd43470bb6c71ae58fc7bec6d1a99ca76988ae46  llvm-toolchain-minimal-23.1.2-linux-amd64-musl.tar.zst
30d7e26829ccee2305fc0c4d75020e9df00bee05dbc5d27364bce73adda28eef  llvm-toolchain-minimal-23.1.2-linux-arm64-musl.tar.zst
209a196e1fafa11d3871c7eed0703ea7a8a28a1edfe2324c53f5c1fafc9b5cbf  llvm-toolchain-minimal-23.1.2-windows-amd64-msvc.tar.zst
a9367afb8da672e6b021edcdb617090458194d6afb8cbe663954ce646da62286  llvm-toolchain-minimal-23.1.2-windows-amd64.tar.zst
2dacf871ba471d90f1fd2c07c7b6c12df516ffa23b317a6a437169016fd2310e  llvm-toolchain-minimal-23.1.2-windows-arm64-msvc.tar.zst
c3e82f1f271b63b126277b2bb75d22da2fa9ef248780ae280457d2605c167f94  llvm-toolchain-minimal-23.1.2-windows-arm64.tar.zst
EOF
curl -fsSLO "${STATIC_CLANG_URL}"
sha256sum -c "${STATIC_CLANG_FILENAME}.sha256"
tar -C ${TOOLCHAIN_PATH} -xf "${STATIC_CLANG_FILENAME}"
popd

# configure target triple
DEFAULT_POLICY="manylinux_2_38"
if ldd /bin/ls 2>&1 | grep -q 'musl'; then
	DEFAULT_POLICY="musllinux_1_2"
fi
if [ "${AUDITWHEEL_POLICY:-}" == "" ]; then
	AUDITWHEEL_POLICY="${DEFAULT_POLICY}"
fi
if [ "${AUDITWHEEL_ARCH:-}" == "" ]; then
	AUDITWHEEL_ARCH="${DEFAULT_ARCH}"
fi
if [ "${AUDITWHEEL_PLAT:-}" == "" ]; then
	AUDITWHEEL_PLAT="${AUDITWHEEL_POLICY}-${AUDITWHEEL_ARCH}"
fi
case "${AUDITWHEEL_PLAT}" in
	manylinux*-armv7l) TARGET_TRIPLE=armv7-unknown-linux-gnueabihf;;
	musllinux*-armv7l) TARGET_TRIPLE=armv7-alpine-linux-musleabihf;;
	manylinux*-ppc64le) TARGET_TRIPLE=powerpc64le-unknown-linux-gnu;;
	musllinux*-ppc64le) TARGET_TRIPLE=powerpc64le-alpine-linux-musl;;
	manylinux*-*) TARGET_TRIPLE=${AUDITWHEEL_ARCH}-unknown-linux-gnu;;
	musllinux*-*) TARGET_TRIPLE=${AUDITWHEEL_ARCH}-alpine-linux-musl;;
esac
case "${AUDITWHEEL_PLAT}" in
	*-riscv64) M_ARCH="-march=rv64gc";;
	*-x86_64) M_ARCH="-march=x86-64";;
	*-armv7l) M_ARCH="-march=armv7a";;
	manylinux*-i686) M_ARCH="-march=k8 -mtune=generic";;  # same as gcc manylinux2014 / manylinux_2_28
	musllinux*-i686) M_ARCH="-march=pentium-m -mtune=generic";;  # same as gcc musllinux_1_2
esac
GCC_TRIPLE=$(gcc -dumpmachine)

pushd "${TOOLCHAIN_PATH}/bin"
ln -s clang "${TOOLCHAIN_PATH}/bin/gcc"
ln -s clang "${TOOLCHAIN_PATH}/bin/cc"
ln -s clang-cpp "${TOOLCHAIN_PATH}/bin/cpp"
ln -s clang++ "${TOOLCHAIN_PATH}/bin/g++"
ln -s clang++ "${TOOLCHAIN_PATH}/bin/c++"
ln -s lld "${TOOLCHAIN_PATH}/bin/ld"
popd

cat<<EOF >"${TOOLCHAIN_PATH}/bin/${AUDITWHEEL_PLAT}.cfg"
	-target ${TARGET_TRIPLE}
	${M_ARCH:-}
	--gcc-toolchain=${DEVTOOLSET_ROOTPATH:-}/usr
	--gcc-triple=${GCC_TRIPLE}
EOF

cat<<EOF >"${TOOLCHAIN_PATH}/bin/clang.cfg"
	@${AUDITWHEEL_PLAT}.cfg
	-fuse-ld=lld
EOF

cat<<EOF >"${TOOLCHAIN_PATH}/bin/clang++.cfg"
	@${AUDITWHEEL_PLAT}.cfg
	-fuse-ld=lld
EOF

cat<<EOF >"${TOOLCHAIN_PATH}/bin/clang-cpp.cfg"
	@${AUDITWHEEL_PLAT}.cfg
EOF
