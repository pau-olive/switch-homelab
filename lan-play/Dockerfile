# Cliente de switch-lan-play (spacemeowx2) en un contenedor con red del host.
# El binario se descarga de las releases oficiales y se comprueba su SHA-256.
FROM debian:bookworm-slim
ARG LANPLAY_VERSION=v0.2.3
ARG LANPLAY_SHA256=
RUN apt-get update \
 && apt-get install -y --no-install-recommends libpcap0.8 ca-certificates iproute2 curl \
 && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL -o /usr/local/bin/lan-play \
      "https://github.com/spacemeowx2/switch-lan-play/releases/download/${LANPLAY_VERSION}/lan-play-linux" \
 && if [ -n "$LANPLAY_SHA256" ]; then echo "$LANPLAY_SHA256  /usr/local/bin/lan-play" | sha256sum -c -; fi \
 && chmod +x /usr/local/bin/lan-play
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
ENTRYPOINT ["/entrypoint.sh"]
