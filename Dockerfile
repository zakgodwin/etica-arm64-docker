# Etica (EGAZ/ETI) full node — core-geth (go-ethereum fork), aarch64.
# Two blockers solved here:
#  1) bookworm gcc-12 ICEs on zstd huf_decompress.c on arm64 -> build on bullseye (gcc-10).
#  2) core-geth ships an x86_64-only librandomx.a. Etica uses VANILLA RandomX
#     (verified: standard randomx.h API + default Argon salt "RandomX" in the shipped .a,
#     FlagDefault + seedHash integration). So build stock tevador RandomX for aarch64
#     and drop it in -> byte-identical, validates at every height.
FROM golang:1.22-bullseye AS builder
RUN apt-get update && apt-get install -y --no-install-recommends \
        git make gcc g++ cmake libc6-dev ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# --- Build standard RandomX for aarch64 -> librandomx.a ---
RUN git clone --depth 1 https://github.com/tevador/RandomX.git /randomx \
 && cd /randomx \
 && cmake -B build -DCMAKE_BUILD_TYPE=Release -DARCH=native . \
 && cmake --build build -j2 \
 && test -f build/librandomx.a

ARG ETICA_REPO=https://github.com/etica/core-geth.git
RUN git clone --depth 1 ${ETICA_REPO} /src
WORKDIR /src
# Replace the committed x86_64 librandomx.a with our aarch64 build
RUN cp /randomx/build/librandomx.a /src/params/mutations/lib/linux/librandomx.a
# RandomX uses fegetenv/fesetenv from libm; aarch64 link needs explicit -lm
# (the x86 prebuilt masked this). Append -lm to the cgo linux LDFLAGS.
RUN sed -i '/cgo linux LDFLAGS/ s/-lstdc++/-lstdc++ -lm/' params/mutations/randomx.go \
 && grep -n 'cgo linux LDFLAGS' params/mutations/randomx.go
# Cap parallelism (other services share the Pi)
ENV GOMAXPROCS=2 GOFLAGS=-p=2
# Produces /src/build/bin/geth
RUN make geth && /src/build/bin/geth version

FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates libstdc++6 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=builder /src/build/bin/geth /usr/local/bin/geth
RUN useradd -m -u 1000 etica && mkdir -p /data && chown etica:etica /data
USER etica
EXPOSE 8545 30303 30303/udp
ENTRYPOINT ["geth"]
