#!/usr/bin/env bash
set -euo pipefail

trap 'docker compose down --remove-orphans >/dev/null 2>&1 || true' EXIT

echo "[1/3] Rodando testes unitarios"
docker compose run --rm cpp-unit
docker compose run --rm go-unit
docker compose run --rm rust-unit
docker compose run --rm elixir-unit

echo "[2/3] Subindo os 4 servidores"
docker compose up -d cpp-server go-server rust-server elixir-server

echo "[3/3] Rodando tester_linda.cpp nos 4 servidores"
docker compose build tester >/dev/null
project_name="${COMPOSE_PROJECT_NAME:-$(basename "$(pwd)" | tr '[:upper:]' '[:lower:]')}"
network_name="$(docker network ls \
  --filter "label=com.docker.compose.project=${project_name}" \
  --filter "label=com.docker.compose.network=default" \
  --format '{{.Name}}' | head -n 1)"
tester_image="${project_name}-tester"

if [[ -z "${network_name}" ]]; then
  echo "Falha ao resolver rede/imagem do tester."
  exit 1
fi

if ! docker image inspect "${tester_image}" >/dev/null 2>&1; then
  echo "Falha ao resolver rede/imagem do tester."
  exit 1
fi

docker run --rm --network "${network_name}" "${tester_image}" /app/run_tester_all.sh

echo "Validacao completa com sucesso."
