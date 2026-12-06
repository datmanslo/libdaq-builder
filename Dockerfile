# syntax=docker/dockerfile:1
FROM ubuntu:26.04 AS dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential autoconf automake libtool pkg-config autoconf-archive \
    git ca-certificates libpcap-dev libmnl-dev linux-libc-dev libcmocka-dev \
    && rm -rf /var/lib/apt/lists/*

FROM dependencies AS build
ARG DAQ_REF=master
ARG BUILD_JOBS
WORKDIR /src
RUN git init && git remote add origin https://github.com/snort3/libdaq.git \
    && git fetch --depth=1 origin "$DAQ_REF" && git checkout --detach FETCH_HEAD \
    && git rev-parse HEAD > /tmp/libdaq-revision
# Modern glibc exports stat directly even when __USE_EXTERN_INLINES is defined.
# Restrict the compatibility adjustment to upstream test mocks.
RUN sed -i 's/^#ifdef __USE_EXTERN_INLINES$/#if defined(__USE_EXTERN_INLINES) \&\& !__GLIBC_PREREQ(2, 33)/' test/api_base_test.c
RUN ./bootstrap && ./configure --prefix=/usr/local --disable-netmap-module --disable-divert-module \
    && make -j"${BUILD_JOBS:-$(nproc)}" \
    && make -j"${BUILD_JOBS:-$(nproc)}" check \
    && make DESTDIR=/out install \
    && for module in afpacket bpf dump fst nfq pcap savefile trace gwlb; do \
         test -f "/out/usr/local/lib/daq/daq_${module}.so" || exit 1; \
       done \
    && install -D /tmp/libdaq-revision /out/usr/local/share/libdaq/revision

FROM scratch AS artifacts
COPY --from=build /out/ /

FROM build AS package
RUN apt-get update && apt-get install -y --no-install-recommends debhelper dpkg-dev fakeroot \
    && rm -rf /var/lib/apt/lists/*
COPY debian/ /src/debian/
RUN make distclean && \
    version=$(sed -n 's/^m4_define(\[daq_\(major\|minor\|patch\|sublevel\)_version\], \[\([0-9]*\)\])$/\2/p' configure.ac | paste -sd.) && \
    test -n "$version" && \
    revision=$(git rev-parse --short=12 HEAD) && \
    date=$(git show -s --format=%cd --date=format:%Y%m%d HEAD) && \
    printf 'libdaq3 (%s+git%s.%s-1) unstable; urgency=medium\n\n  * Automated upstream build.\n\n -- LibDAQ Builder <builder@example.invalid>  %s\n' "$version" "$date" "$revision" "$(git show -s --format=%cD HEAD)" > debian/changelog && \
    dpkg-buildpackage -us -uc -b -jauto && \
    mkdir /packages && cp /*.deb /packages/ && \
    cp /tmp/libdaq-revision /packages/upstream-revision.txt

FROM ubuntu:26.04 AS package-test
COPY --from=package /packages/ /packages/
RUN apt-get update && apt-get install -y --no-install-recommends /packages/*.deb pkg-config gcc libc6-dev \
    && pkg-config --modversion libdaq \
    && test -x /usr/bin/daqtest && test -x /usr/bin/daqtest-static \
    && for tool in daqtest daqtest-static; do ldd /usr/bin/$tool > /tmp/ldd && ! grep -q 'not found' /tmp/ldd || exit 1; done \
    && printf '#include <daq.h>\nint main(void) { return daq_version_number() == 0; }\n' > /tmp/smoke.c \
    && gcc /tmp/smoke.c $(pkg-config --cflags --libs libdaq) -o /tmp/smoke \
    && /tmp/smoke \
    && for module in afpacket bpf dump fst nfq pcap savefile trace gwlb; do \
         file="/usr/lib/$(gcc -print-multiarch)/daq/daq_$module.so"; \
         test -f "$file" && ldd "$file" > /tmp/ldd && ! grep -q 'not found' /tmp/ldd || exit 1; \
       done

FROM scratch AS packages
COPY --from=package-test /packages/ /

FROM dependencies AS builder
COPY --from=build /out/ /
RUN ldconfig && pkg-config --modversion libdaq
