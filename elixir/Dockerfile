FROM elixir:1.17
WORKDIR /app
COPY elixir /app
RUN mix compile
EXPOSE 55004
ENV LINDA_PORT=55004
CMD ["mix", "run", "--no-halt", "-e", "Linda.Main.start()"]
