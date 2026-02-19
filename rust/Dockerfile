FROM rust:bookworm AS build
WORKDIR /app
COPY rust /app
RUN cargo build --release

FROM debian:bookworm-slim
WORKDIR /app
COPY --from=build /app/target/release/linda-rust /app/linda-rust
EXPOSE 55003
ENV LINDA_PORT=55003
CMD ["/app/linda-rust"]
