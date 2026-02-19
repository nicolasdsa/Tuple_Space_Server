#!/usr/bin/env bash
set -euo pipefail

targets=(
  "cpp-server:55001"
  "go-server:55002"
  "rust-server:55003"
  "elixir-server:55004"
)

for target in "${targets[@]}"; do
  host="${target%%:*}"
  port="${target##*:}"
  echo "==== Rodando tester em ${host}:${port} ===="

  success=0
  for attempt in $(seq 1 30); do
    if /app/tester_linda "$host" "$port"; then
      success=1
      break
    fi
    echo "Tentativa ${attempt}/30 falhou para ${host}:${port}; aguardando..."
    sleep 1
  done

  if [[ "$success" -ne 1 ]]; then
    echo "Falha: tester nao conseguiu validar ${host}:${port}"
    exit 1
  fi

done

echo "Todos os 4 servidores passaram no programa teste."
