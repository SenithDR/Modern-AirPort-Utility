FROM --platform=$BUILDPLATFORM golang:1.23-alpine AS builder

ARG TARGETOS
ARG TARGETARCH
ARG VERSION=1.2.0-alpha

WORKDIR /src/standalone
COPY standalone/go.mod standalone/go.sum ./
RUN go mod download

COPY standalone/ ./
RUN CGO_ENABLED=0 GOOS="${TARGETOS}" GOARCH="${TARGETARCH}" \
    go build -trimpath -ldflags "-s -w -X github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config.Version=${VERSION}" \
    -o /out/tarmac-service ./cmd/tarmac-service

FROM gcr.io/distroless/static-debian12:nonroot

COPY --from=builder /out/tarmac-service /tarmac-service

ENV TARMAC_DATA_DIR=/data
ENV TARMAC_PORT=3232
ENV TARMAC_BIND=0.0.0.0
ENV TARMAC_TLS_MODE=self-signed

EXPOSE 3232
VOLUME ["/data"]

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD ["/tarmac-service", "healthcheck", "--data-dir", "/data"]

ENTRYPOINT ["/tarmac-service", "run", "--non-interactive", "--data-dir", "/data"]
