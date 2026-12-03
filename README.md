# mealie-legacy-cpu

> [!NOTE]
> This image is built for the AMD Turion II Neo N54L in an HP ProLiant
> MicroServer: a 2010 K10 core with SSE3, POPCNT and SSE4a, and no
> SSSE3, SSE4.1, SSE4.2 or AVX, which makes it x86-64-v1. NumPy's
> published wheels assume x86-64-v2, so upstream Mealie dies on that
> CPU at startup with an illegal instruction: exit code 132, and
> nothing in the log. If `grep -m1 -o sse4_2 /proc/cpuinfo` prints
> anything on your machine, use [upstream Mealie][mealie] instead.

[Mealie][mealie] with NumPy rebuilt from source so it runs on x86-64
CPUs that predate SSE4.2, and started as an unprivileged user rather
than root. Everything else is the upstream image as published.

## Using it

```yaml
services:
  mealie:
    image: ghcr.io/biscuitvixen/mealie-legacy-cpu:v3.31.0
```

Tags match the upstream release they are built from. The entrypoint,
port, volume and environment variables are upstream's, so [Mealie's
documentation][docs] applies, with one exception below. Only
`linux/amd64` is published; an arm machine has no use for it.

### It never runs as root

Upstream's image starts as root: its entrypoint re-owns `/app` to the
user named by `PUID` and `PGID`, 911 by default, then switches to that
user. This image starts as uid 911 instead, so no process in the
container ever has root, and `PUID` and `PGID` have no effect. A data
volume created by upstream is already owned by 911 and works as it is.
To run as another user, set it in Compose and give that user the data
directory, a step upstream's entrypoint would otherwise take:

```yaml
    user: "1000:1000"
```

## What changes

From 2.4.0, NumPy builds with x86-64-v2 as its baseline, so every
compiled routine may use SSE4.2 and POPCNT without first asking the
CPU. Its build accepts `-Dcpu-baseline=none` to lift that requirement,
and the [2.4.0 release notes][notes] name it as the way to support
older CPUs. The `Dockerfile` takes the NumPy version upstream Mealie
resolved, builds that same version with no baseline, and installs it
over the original. The SSE4.2, AVX2 and AVX-512 routines are still
compiled in and chosen at run time from what the CPU reports, so a
newer CPU running this image loses nothing.

NumPy is built without BLAS, which also drops the OpenBLAS the wheel
bundles. Mealie uses NumPy for fuzzy matching and ingredient parsing,
not linear algebra, so the slower internal routines go unnoticed.

## How it is tested

Every build runs the image under QEMU's user-mode emulator as an
`Opteron_G3`, the K10 generation the N54L belongs to, and imports
Mealie and every compiled extension module installed beside it. The
unmodified upstream image goes through the same test and must die
with exit code 132; if it ever passes, the emulator has stopped
reproducing the fault and the build fails rather than trusting the
other result. On the real N54L, upstream v3.31.0 fails and this image
runs.

The test covers code that runs when a library loads, which is where
NumPy failed. Code that only runs when a function is called is not
exercised, so a dependency that compiles SSE4.2 into one routine
without checking the CPU would still get through.

## Updates

Dependabot proposes each new Mealie release as a pull request, which
builds and tests the new image; merging it publishes the tag. Its
seven-day cooldown cannot apply to Mealie, because Dependabot reads
publication dates from Docker Hub only and lets an image from any other
registry through at once, so a pull request is merged no sooner than a
week after the release it proposes.

## Licence

Mealie is © the [Mealie contributors][mealie] and licensed under the
[GNU Affero General Public License v3.0][agpl]; this repository is
under the same licence. It is not affiliated with the Mealie project,
so report problems with the image here rather than upstream.

[mealie]: https://github.com/mealie-recipes/mealie
[docs]: https://docs.mealie.io/
[notes]: https://numpy.org/doc/stable/release/2.4.0-notes.html
[agpl]: LICENSE
