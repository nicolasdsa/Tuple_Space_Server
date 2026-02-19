# Projeto Final - Servidor de Espaco de Tuplas 

Implementacao do mesmo servidor em 4 linguagens:
- C++
- Go
- Rust 
- Elixir

Todas usam a mesma semantica:
- `WR chave valor` -> `OK`
- `RD chave` -> bloqueia ate existir e retorna `OK valor`
- `IN chave` -> bloqueia ate existir, remove FIFO e retorna `OK valor`
- `EX chave_entrada chave_saida svc_id`
  - remove FIFO de `chave_entrada`
  - aplica servico (`1=upper`, `2=reverse`, `3=length`)
  - escreve em `chave_saida` e retorna `OK`
  - se servico inexistente: `NO-SERVICE`

## Portas
Todas no intervalo recomendado (49152-65535):
- C++: `55001`
- Go: `55002`
- Rust: `55003`
- Elixir: `55004`

## Rodar um servidor especifico via Docker Compose

```bash
docker compose up --build cpp-server
```

Troque por `go-server`, `rust-server` ou `elixir-server`.

## Rodar os testes unitarios (um por linguagem)

```bash
docker compose run --rm cpp-unit
docker compose run --rm go-unit
docker compose run --rm rust-unit
docker compose run --rm elixir-unit
```

## Rodar o programa teste do capitulo 11 nos 4 servidores

```bash
docker compose up -d --build cpp-server go-server rust-server elixir-server
docker compose build tester
docker run --rm --network tuple_space_server_default tuple_space_server-tester /app/run_tester_all.sh
docker compose down
```

Se o nome da pasta/projeto for `Tuple_Space_Server`, o prefixo padrao do Compose sera `tuple_space_server`; ajuste rede/imagem se usar outro nome.

## Validacao completa em um comando

```bash
./scripts/run_full_validation.sh
```

Esse script executa:
1. testes unitarios das 4 linguagens;
2. sobe os 4 servidores;
3. roda `tester_linda.cpp` contra os 4;
4. encerra o ambiente.
