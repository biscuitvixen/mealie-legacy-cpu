# Mealie, with NumPy rebuilt for x86-64 CPUs that predate SSE4.2.
#
# From 2.4.0, NumPy's x86 build sets x86-64-v2 as its baseline: every
# compiled routine may use SSE4.2 and POPCNT without asking the CPU
# first, so on an older processor `import numpy` dies with SIGILL. The
# build accepts `cpu-baseline=none` to lift that requirement, which the
# published wheels do not use. This image rebuilds the exact NumPy
# version upstream Mealie resolved, with no baseline, and swaps it in.
# The faster SSE4.2, AVX2 and AVX-512 routines are still compiled and
# chosen at run time by CPUID, so a modern CPU loses nothing.
#
# NumPy is built without BLAS. The wheel's bundled OpenBLAS is left
# out with it, and Mealie uses NumPy for fuzzy matching and ingredient
# parsing, not linear algebra, so the slower internal routines go
# unnoticed.
#
# Both stages start from the same upstream image, so the wheel is
# compiled against the Python and glibc it runs on, and the compiler
# stays behind in the first stage.
FROM ghcr.io/mealie-recipes/mealie:v3.32.0@sha256:fcf6e2da559d9cc5f8409218c735a5d95d41ba3dfb1796013807acea8258a112 AS numpy

USER root
RUN apt-get update \
 && apt-get install -y --no-install-recommends gcc g++ \
 && rm -rf /var/lib/apt/lists/*

# Build the version upstream already resolved, so every other package's
# requirements stay satisfied.
RUN version=$(python -c 'import importlib.metadata as m; print(m.version("numpy"))') \
 && pip wheel --no-cache-dir --no-deps --no-binary numpy --wheel-dir /wheels \
      -Csetup-args=-Dcpu-baseline=none \
      -Csetup-args=-Dblas=none -Csetup-args=-Dlapack=none \
      -Csetup-args=-Dallow-noblas=true \
      "numpy==${version}"

FROM ghcr.io/mealie-recipes/mealie:v3.32.0@sha256:fcf6e2da559d9cc5f8409218c735a5d95d41ba3dfb1796013807acea8258a112

USER root
RUN --mount=type=bind,from=numpy,source=/wheels,target=/wheels \
    pip install --no-cache-dir --no-deps --force-reinstall /wheels/numpy-*.whl \
 && pip check

# Upstream starts as root and its entrypoint drops to PUID:PGID, 911 by
# default. Starting as 911 skips the root step, so PUID and PGID have no
# effect and a data volume from upstream keeps working as it is.
USER 911:911
