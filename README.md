# etica-arm64-docker

Run an **Etica (EGAZ/ETI) full node on ARM64** (Raspberry Pi 5, etc.) in Docker.

Etica's `core-geth` doesn't ship an aarch64 build, and its RandomX integration ships an
**x86-only `librandomx.a`** — so a naive ARM build fails. This Dockerfile solves every
blocker and produces a working `geth` for aarch64.

## Blockers solved (so you don't have to)
1. **gcc-12 ICE on zstd** — Debian *bookworm*'s gcc-12 crashes (internal compiler error) compiling
   zstd's `huf_decompress.c` on aarch64. Built on **bullseye (gcc-10)** instead.
2. **x86-only `librandomx.a`** — core-geth bundles an x86 static lib. We build **stock tevador
   RandomX for aarch64** and drop it in. (Verified safe: core-geth uses the standard `randomx.h`
   API + `FlagDefault` + a contract `seedHash`, and the shipped lib's Argon salt is the default
   `"RandomX"` — i.e. **vanilla RandomX**, so the ARM build is byte-identical and validates every
   block, including post-RandomX-hardfork ones.)
3. **Missing `-lm`** — RandomX uses `fegetenv`/`fesetenv` from libm; aarch64 linking needs an
   explicit `-lm` that the x86 prebuilt masked. Appended to the cgo linux LDFLAGS.

## Usage
```bash
docker compose up -d --build      # builds RandomX + geth (~10-20 min on a Pi 5)
docker compose logs -f            # watch it sync
docker exec etica-node geth attach --exec 'eth.blockNumber' /data/geth.ipc
```
RPC: `http://127.0.0.1:8545` · Chain ID **61803**.

### Fast sync tip
A from-scratch EVM sync is slow on a Pi. If you have a synced Etica datadir elsewhere, stop that
node cleanly and copy its `geth/chaindata` into this node's volume
(`/var/lib/docker/volumes/<project>_etica-data/_data/geth/`), `chown -R 1000:1000`, then start.

### Mining
- **EGAZ** (the gas coin) is **etchash/GPU** — uncomment the `--mine`/`--miner.etherbase` flags in
  `docker-compose.yml`, expose `8545` to your LAN, and point a getWork GPU miner
  (`ethminer -P http://<host>:8545`, or lolMiner/T-Rex ETCHASH) at it.
- **ETI** (the token) is **RandomX/CPU**, minted via the ETI contract through a coordinator
  (eticapool) — a separate component.

## License
The Etica software is the property of its respective authors. This repo only contains the
aarch64 Docker build recipe.
