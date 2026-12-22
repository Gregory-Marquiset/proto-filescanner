ARG EXAV_VERSION=0.0.3

FROM ghcr.io/sylvinus/exav:${EXAV_VERSION} AS exav

FROM docker.io/library/debian:bookworm-slim
ARG EXAV_VERSION
ENV EXAV_VERSION=${EXAV_VERSION}

RUN apt-get update \
 && apt-get install -y --no-install-recommends clamav-freshclam curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*

# pas de clamd dans le builder : on retire la notification qui finit en ERROR
RUN sed -i "/^NotifyClamd/d" /etc/clamav/freshclam.conf

COPY --from=exav /exav /usr/local/bin/exav
COPY build.sh /usr/local/bin/build.sh

RUN chmod +x /usr/local/bin/build.sh \
 && mkdir -p /var/lib/clamav \
 && chown clamav:clamav /var/lib/clamav

ENTRYPOINT ["/usr/local/bin/build.sh"]
