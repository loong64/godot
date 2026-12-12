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
        zstd \
 && yum clean all \
 && :

ENV PIP_EXTRA_INDEX_URL=https://gitlab.com/api/v4/projects/65746188/packages/pypi/simple
RUN : \
 && pip install -U pip \
 && pip install scons==4.4 zstandard \
 && :

# Clang
ARG RUNNER_ARCH
RUN : \
 && cd /opt \
 && curl -LO https://github.com/loong64/godot/raw/refs/heads/master/install-static-clang.sh \
 && bash ./install-static-clang.sh \
 && rm -f ./install-static-clang.sh \
 && :

ENV PATH="/opt/clang/bin:$PATH"

RUN git config --global --add safe.directory "*"
