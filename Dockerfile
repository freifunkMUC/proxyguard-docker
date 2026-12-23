FROM docker.io/golang:1.27.5-alpine AS builder

RUN apk add make minisign

WORKDIR /usr/local/src

ARG VERSION
# Upstream's release signing key, from the release notes on codeberg.org/eduVPN/proxyguard.
ARG MINISIGN_PUBKEY=RWQHPMlqMQmUygeB0/sVeZiHgH5E9oICMcYHk9PBUekQ98cyloCUfE9a

# The signed file name is checked too, so an older release cannot pass for this one.
RUN set -eu; file="proxyguard-${VERSION#v}.tar.xz"; \
    url="https://codeberg.org/eduVPN/proxyguard/releases/download/$VERSION/$file"; \
    wget -O "$file" "$url"; \
    wget -O "$file.minisig" "$url.minisig"; \
    comment=$(minisign -V -Q -P "$MINISIGN_PUBKEY" -m "$file"); \
    printf '%s\n' "$comment" | tr '\t' '\n' | grep -qxF "file:$file"; \
    mkdir proxyguard; tar -xJf "$file" -C proxyguard --strip-components=1

RUN cd proxyguard; CGO_ENABLED=0 make server


FROM docker.io/alpine:3.24.4

RUN apk upgrade --no-cache

WORKDIR /usr/local/bin
COPY --from=builder /usr/local/src/proxyguard/proxyguard-server /usr/local/bin/

ENV TO=127.0.0.1:51820

ENV LISTEN_PORT=51821
EXPOSE $LISTEN_PORT/tcp

CMD ["/bin/sh", "-c", "exec proxyguard-server --listen \"[::]:$LISTEN_PORT\" --to \"$TO\""]
