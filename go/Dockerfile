FROM golang:1.24-bookworm AS build
WORKDIR /app
COPY go /app
RUN go build -o /out/linda-go-server ./cmd/server

FROM debian:bookworm-slim
WORKDIR /app
COPY --from=build /out/linda-go-server /app/linda-go-server
EXPOSE 55002
ENV LINDA_PORT=55002
CMD ["/app/linda-go-server"]
