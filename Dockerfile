FROM rust:1.75-alpine AS builder

RUN apk add --no-cache musl-dev

WORKDIR /app
COPY Cargo.toml Cargo.lock ./
COPY src/ src/
COPY migrations/ migrations/

RUN cargo build --release

FROM alpine:latest
RUN apk add --no-cache ca-certificates
WORKDIR /app

COPY --from=builder /app/target/release/leaderboard-api /app/
COPY --from=builder /app/migrations /app/migrations

EXPOSE 3000
CMD ["./leaderboard-api"]
