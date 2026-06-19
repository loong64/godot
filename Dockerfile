FROM ghcr.io/loong64/anolis:23

RUN : \
 && yum install --allowerasing -y \
        ca-certificates \
        curl \
        gcc-c++ \
        git \
        libatomic-static \
        libstdc++-static \
        patch \
        pkgconfig \
        python3-pip \
        python3-setuptools \
        wayland-devel \
 && yum clean all \
 && :

# SCons
RUN : \
 && pip install scons==4.4

# Clang
ARG RUNNER_ARCH
RUN : \
 && cd /opt \
 && curl -LO https://github.com/loong64/static-clang-build/raw/refs/heads/main/install-static-clang.sh \
 && bash ./install-static-clang.sh \
 && rm -f ./install-static-clang.sh \
 && :

ENV PATH="/opt/clang/bin:$PATH"

RUN git config --global --add safe.directory "*"
