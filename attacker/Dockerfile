FROM alpine:3.22
RUN apk add --no-cache bash curl findutils
RUN addgroup -S attacker && adduser -S -G attacker attacker
WORKDIR /workspace
COPY scenario.sh /workspace/scenario.sh
COPY scripts/traffic.sh /workspace/traffic.sh
RUN chmod 755 /workspace/scenario.sh /workspace/traffic.sh
USER attacker
CMD ["sleep", "infinity"]
