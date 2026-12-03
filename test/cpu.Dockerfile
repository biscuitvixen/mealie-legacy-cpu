# Runs imports.py inside an image on an emulated AMD K10 CPU (QEMU's
# Opteron_G3: SSE3, POPCNT and SSE4a, no SSSE3 or SSE4.x) and records
# the exit code. An instruction the CPU lacks ends the import with
# SIGILL, exit code 132.
#
# QEMU runs in user mode, translating one process, so it needs no
# kernel registration or privileges, and the emulator and busybox come
# from a Debian stage built for the runner's own architecture. QEMU is
# started as a child of busybox rather than as the container's first
# process: it reports the guest's fault by raising SIGILL on itself,
# and the kernel discards a signal that a namespace's init process
# raises on itself, which leaves the build hanging. Only the first
# process is emulated, so the check covers what Python loads into
# itself and not anything it starts.
ARG BASE=scratch

FROM --platform=$BUILDPLATFORM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS qemu
RUN apt-get update \
 && apt-get install -y --no-install-recommends qemu-user busybox-static

FROM --platform=linux/amd64 ${BASE} AS run
COPY --from=qemu /usr/bin/qemu-x86_64 /bin/busybox /usr/local/bin/
COPY imports.py /imports.py
# Importing the app creates /app/data, which only root can do here.
USER root
RUN ["/usr/local/bin/busybox", "sh", "-c", "ulimit -c 0; /usr/local/bin/qemu-x86_64 -cpu Opteron_G3 /opt/mealie/bin/python /imports.py; echo $? > /exit-code"]

FROM scratch
COPY --from=run /exit-code /
