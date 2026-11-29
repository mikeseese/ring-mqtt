# Fork change: pinned to an exact Node version, Alpine release, and digest, so the runtime
# only changes here and .github/workflows/runtime-check.yml can tell weekly
# whether it is vulnerable. Bump all three together:
#   docker buildx imagetools inspect node:<version>-alpine<release>
FROM node:22.23.5-alpine3.24@sha256:1314fb30ec37592d5845e5a160d522c0e680972aa534549940b8d73bde88481a

ENV LANG="C.UTF-8" \
    PS1="$(whoami)@$(hostname):$(pwd)$ " \
    S6_BEHAVIOUR_IF_STAGE2_FAILS=2 \
    S6_CMD_WAIT_FOR_SERVICES=1 \
    S6_CMD_WAIT_FOR_SERVICES_MAXTIME=0 \
    S6_SERVICES_GRACETIME=10000 \
    TERM="xterm-256color"

# Fork change: every download below is checked against a sha256 (from
# GitHub's published release-asset digests) or fetched by commit SHA, so a
# moved tag or a replaced release asset fails the build instead of landing
# in the image. Only x86_64 is supported, since only it has checksums here.
# To bump a version, update its version and checksum together.
COPY . /app/ring-mqtt
RUN S6_VERSION="v3.2.2.0" && \
    S6_NOARCH_SHA256="85848f6baab49fb7832a5557644c73c066899ed458dd1601035cf18e7c759f26" && \
    S6_X86_64_SHA256="5a09e2f1878dc5f7f0211dd7bafed3eee1afe4f813e872fff2ab1957f266c7c0" && \
    BASHIO_COMMIT="f788a0b8e944c5fed623225fe37af8dda97ac2f2" && \
    GO2RTC_VERSION="v1.9.14" && \
    GO2RTC_AMD64_SHA256="32d616af226bd731678ffde328b94cfb94e30339bfefc469cfb76323144615a6" && \
    APK_ARCH="$(apk --print-arch)" && \
    if [ "${APK_ARCH}" != "x86_64" ]; then \
        echo >&2 "ERROR: Unsupported architecture '$APK_ARCH' (this fork pins x86_64 checksums only)"; \
        exit 1; \
    fi && \
    apk add --no-cache tar xz git bash curl jq tzdata mosquitto-clients && \
    curl -fL -s -o /tmp/s6-noarch.tar.xz "https://github.com/just-containers/s6-overlay/releases/download/${S6_VERSION}/s6-overlay-noarch.tar.xz" && \
    echo "${S6_NOARCH_SHA256}  /tmp/s6-noarch.tar.xz" | sha256sum -c - && \
    tar -Jxpf /tmp/s6-noarch.tar.xz -C / && \
    curl -fL -s -o /tmp/s6-arch.tar.xz "https://github.com/just-containers/s6-overlay/releases/download/${S6_VERSION}/s6-overlay-x86_64.tar.xz" && \
    echo "${S6_X86_64_SHA256}  /tmp/s6-arch.tar.xz" | sha256sum -c - && \
    tar -Jxpf /tmp/s6-arch.tar.xz -C / && \
    mkdir -p /etc/fix-attrs.d && \
    mkdir -p /etc/services.d && \
    cp -a /app/ring-mqtt/init/s6/* /etc/. && \
    chmod +x /etc/cont-init.d/*.sh && \
    chmod +x /etc/services.d/ring-mqtt/* && \
    rm -Rf /app/ring-mqtt/init && \
    curl -fL -s -o /usr/local/bin/go2rtc "https://github.com/AlexxIT/go2rtc/releases/download/${GO2RTC_VERSION}/go2rtc_linux_amd64" && \
    echo "${GO2RTC_AMD64_SHA256}  /usr/local/bin/go2rtc" | sha256sum -c - && \
    chmod +x /usr/local/bin/go2rtc && \
    rm -rf /app/ring-mqtt/bin && \
    curl -fL -s -o /tmp/bashio.tar.gz "https://github.com/hassio-addons/bashio/archive/${BASHIO_COMMIT}.tar.gz" && \
    mkdir /tmp/bashio && \
    tar zxvf /tmp/bashio.tar.gz --strip 1 -C /tmp/bashio && \
    mv /tmp/bashio/lib /usr/lib/bashio && \
    ln -s /usr/lib/bashio/bashio /usr/bin/bashio && \
    chmod +x /app/ring-mqtt/scripts/*.sh && \
    mkdir /data && \
    chmod 777 /data /app /run && \
    cd /app/ring-mqtt && \
    chmod +x ring-mqtt.js && \
    chmod +x init-ring-mqtt.js && \
    npm ci --omit=dev && \
    rm -Rf /root/.npm && \
    rm -f -r /tmp/*
ENTRYPOINT [ "/init" ]

EXPOSE 8554/tcp
EXPOSE 55123/tcp

ARG BUILD_VERSION
ARG BUILD_DATE

LABEL \
    io.hass.name="Ring-MQTT with Video Streaming" \
    io.hass.description="Home Assistant Community Add-on for Ring Devices" \
    io.hass.type="addon" \
    io.hass.version=${BUILD_VERSION} \
    maintainer="Tom Sightler <tsightler@gmail.com>" \
    org.opencontainers.image.title="Ring-MQTT with Video Streaming" \
    org.opencontainers.image.description="Intergrate wtih Ring devices using MQTT/RTSP" \
    org.opencontainers.image.authors="Tom Sightler <tsightler@gmail.com> (and various other contributors)" \
    org.opencontainers.image.licenses="MIT" \
    org.opencontainers.image.source="https://github.com/tsightler/ring-mqtt" \
    org.opencontainers.image.documentation="https://github.com/tsightler/README.md" \
    org.opencontainers.image.created=${BUILD_DATE} \
    org.opencontainers.image.version=${BUILD_VERSION}
