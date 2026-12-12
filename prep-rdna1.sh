#!/bin/bash
# Strata on RX 5700 XT (gfx1010, RDNA1), 8 GB + 32 GB RAM.
# Two stages, separately runnable:
#   ./prep-rdna1.sh rocm     install AMD's TheRock ROCm 7.14 gfx101X wheels into terminal/.venv (~10 GB)
#   ./prep-rdna1.sh build    compile the q4_lite engine for gfx1010  -> build-hip/strata
#   ./prep-rdna1.sh convert  build trunk40 view + pack from the model (writes ~50 GB next to it)
#   ./prep-rdna1.sh all
set -e
cd "$(dirname "$0")"
INDEX="https://rocm.nightlies.amd.com/v2/gfx101X-dgpu/"
ROCM_VER="7.14.0a20260612"
MODEL="${MODEL:-/media/simonko/Adata/Qwen4-35B-A3B-abliterated-Mix-31G.gguf}"
OUTDIR="${OUTDIR:-/home/simonko/strata-prep}"   # exFAT partition has no room; root has ~335 GB free

rocm() {
  [ -x terminal/.venv/bin/python ] || python3 -m venv terminal/.venv
  terminal/.venv/bin/python -m pip install --disable-pip-version-check \
      --index-url "$INDEX" "rocm[libraries,devel]==$ROCM_VER"
}

build() {
  # gfx1010 uses the community SDWA dot (STRATA_AMD_COMMUNITY_TUNING=ON by default).
  # q4_lite is the Qwen4-35B-A3B geometry; without it the engine refuses the model.
  PY=terminal/.venv/bin/python
  ROOT=$("$PY" -c 'import sys,subprocess;print(subprocess.check_output([sys.executable.replace("python","rocm-sdk"),"path","--root"],text=True).strip())')
  SP=$(dirname "$ROOT")
  LIBS="$SP/_rocm_sdk_libraries_gfx101X_dgpu"
  CORE="$SP/_rocm_sdk_core"
  echo "ROCm root: $ROOT"
  echo "ROCm libs: $LIBS"
  export HIP_PLATFORM=amd HIP_COMPILER=clang HIP_RUNTIME=rocclr ROCM_PATH="$ROOT" HIP_PATH="$ROOT"
  export PATH="$ROOT/bin:$ROOT/llvm/bin:$PATH"
  export LD_LIBRARY_PATH="$ROOT/lib:$LIBS/lib:$CORE/lib:${LD_LIBRARY_PATH:-}"
  BITCODE="$ROOT/lib/llvm/amdgcn/bitcode"
  [ -d "$BITCODE" ] || BITCODE="$ROOT/amdgcn/bitcode"
  cmake -S engine -B build-hip -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DSTRATA_ENABLE_HIP=ON -DSTRATA_ENABLE_CUDA=OFF \
    -DSTRATA_BUILD_TESTS=OFF -DSTRATA_Q6K_EXPERTS=ON \
    -DSTRATA_GEOMETRY=q4_lite \
    -DCMAKE_HIP_ARCHITECTURES=gfx1010 \
    -DCMAKE_HIP_COMPILER="$ROOT/llvm/bin/clang++" \
    -DCMAKE_HIP_COMPILER_ROCM_ROOT="$ROOT" \
    -DCMAKE_PREFIX_PATH="$ROOT;$LIBS;$CORE" \
    -DCMAKE_HIP_FLAGS="-isystem $ROOT/include --rocm-path=$ROOT --rocm-device-lib-path=$BITCODE"
  cmake --build build-hip --target strata -j 14
  ls -lh build-hip/strata
}

convert() {
  mkdir -p "$OUTDIR"
  # trunk view: drops blk.40 (MTP) and per_layer_token_embd (PLE), splits merged tensors
  python3 terminal/tools/qwen4_split_gguf.py \
      --gguf "$MODEL" --out "$OUTDIR/trunk40.gguf"
  # pack: experts stay in their GGUF quant, dense tensors converted.
  # --experts-bin is required for --mmap-experts (the 31 GB box cannot pin the arena).
  python3 terminal/tools/iq_pack.py \
      --gguf "$OUTDIR/trunk40.gguf" --out "$OUTDIR/pack-trunk40" --compat-bf16 --experts-bin
  echo "pack ready: $OUTDIR/pack-trunk40 (PLE still read from $MODEL via --ple-gguf)"
}

case "${1:-all}" in
  rocm) rocm ;;
  build) build ;;
  convert) convert ;;
  all) rocm; build; convert ;;
  *) echo "usage: $0 {rocm|build|convert|all}"; exit 2 ;;
esac
