FROM gcc:14-bookworm AS build
WORKDIR /app
COPY cpp /app
RUN apt-get update && apt-get install -y --no-install-recommends cmake && rm -rf /var/lib/apt/lists/*
RUN rm -rf /app/build
RUN cmake -S . -B build -DCMAKE_BUILD_TYPE=Release \
    && cmake --build build --target linda_server tuple_space_test

FROM gcc:14-bookworm
WORKDIR /app
COPY --from=build /app/build/linda_server /app/linda_server
EXPOSE 55001
ENV LINDA_PORT=55001
CMD ["/app/linda_server"]
