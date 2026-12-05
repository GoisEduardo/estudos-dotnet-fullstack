# estudos-dotnet-fullstack

Lab de engenharia backend **.NET 10** — projeto de estudo prático espelhando padrões de sistemas distribuídos reais.

## O que este projeto implementa

| Módulo | Descrição | Tecnologias |
|--------|-----------|-------------|
| **Leitura & Cache** | API de cursos/indicadores com cache dois níveis (memória + Redis), single-flight, chaves versionadas, degradação graciosa | Minimal API, `IMemoryCache`, `IDistributedCache`, Redis, Polly |
| **Correção Assíncrona** | Fila de correções com worker idempotente, DLQ com retry exponencial, LLM para correção (JSON Schema), webhook seguro | RabbitMQ → SQS (LocalStack), `BackgroundService`, HMAC + anti-replay + TLS |
| **Tutor RAG** | Ingestão (chunking + embeddings), busca híbrida (vetor + full-text), classificador de pergunta, streaming SSE, histórico | pgvector (HNSW), `tsvector`, OpenAI/Ollama, SSE, EventSource |
| **Observabilidade Full** | Traces E2E, logs estruturados, métricas, dashboards, alertas, testes de carga | OpenTelemetry, Serilog, Prometheus, Grafana, Alertmanager, k6 |
| **Infra & Deploy** | Docker Compose, IaC (OpenTofu/Terraform), CI/CD multi-ambiente, migrations versionadas | GitHub Actions, OpenTofu, Liquibase YAML, ghcr.io |
| **Frontend** | Vue 3 + Vuetify + Pinia, autenticação OIDC, 3 módulos, contract tests, observabilidade web | Vite, TypeScript, `@auth0/auth0-vue`, Pact, OpenTelemetry Web |

**Princípios:** 100% open source, zero vendor lock-in, migrations via código (Liquibase YAML), contract tests para intercambiabilidade, prática deliberada ("olhos fechados").

---

## Arquitetura

```mermaid
graph TB
    subgraph Cliente
        FE[Frontend Vue 3]
    end

    subgraph API["API .NET 10 (Minimal API)"]
        Auth[Auth JWT/OIDC]
        Health[Health Check v1]
        Progresso[Progresso: Cursos/Indicadores]
        Correcao[Correção: Submit + Poll]
        Tutor[Tutor RAG: Stream SSE]
    end

    subgraph Cache["Cache Dois Níveis"]
        L1[L1: MemoryCache]
        L2[L2: Redis]
    end

    subgraph Fila["Processamento Assíncrono"]
        RabbitMQ[(RabbitMQ)]
        SQS[(SQS/LocalStack)]
        Worker[Worker Correção]
        DLQ[(DLQ)]
        LLM[LLM Gateway]
        Webhook[Webhook Seguro]
    end

    subgraph RAG["Tutor RAG"]
        Ingest[Ingestão: Chunk + Embed]
        PGVector[(pgvector + HNSW)]
        Hybrid[Busca Híbrida: Vetor + tsvector]
        Classifier[Classificador Pergunta]
        Stream[Streaming SSE]
    end

    subgraph Obs["Observabilidade"]
        OTel[OpenTelemetry Collector]
        Tempo[(Tempo/Jaeger)]
        Prom[(Prometheus)]
        Grafana[Grafana Dashboards]
        Alert[Alertmanager]
        PG_Obs[(Postgres Observabilidade)]
    end

    subgraph Infra["Infraestrutura"]
        Keycloak[Keycloak OIDC]
        OpenBao[OpenBao Secrets]
        Liquibase[Liquibase Migrations]
        TF[OpenTofu/Terraform]
    end

    FE -->|HTTPS + JWT| API
    Progresso -->|L1 → L2| Cache
    Correcao -->|Publish| RabbitMQ
    Correcao -->|Publish| SQS
    RabbitMQ -->|Consume| Worker
    SQS -->|Consume| Worker
    Worker -->|LLM Call| LLM
    Worker -->|Save Result| PGVector
    Worker -->|Webhook| Webhook
    Worker -.->|Retry/Fail| DLQ
    Tutor -->|Ingest| Ingest
    Ingest -->|Embed + Store| PGVector
    Tutor -->|Hybrid Search| Hybrid
    Hybrid -->|Vector| PGVector
    Hybrid -->|Full Text| PGVector
    Tutor -->|Classify| Classifier
    Tutor -->|Stream| Stream

    API -->|Traces/Logs/Metrics| OTel
    Worker -->|Traces/Logs/Metrics| OTel
    FE -->|Traces/Errors/Vitals| OTel
    OTel --> Tempo
    OTel --> Prom
    Prom --> Grafana
    Prom --> Alert
    API -->|Logs/Metrics| PG_Obs
    Worker -->|Logs/Metrics| PG_Obs
    FE -->|Logs/Metrics| PG_Obs

    API -->|Auth| Keycloak
    API -->|Secrets| OpenBao
    API -->|Migrations| Liquibase
    Infra -->|Provision| TF
```

---

## Quickstart

### Pré-requisitos

- **.NET 10 SDK** (preview)
- **Docker + Docker Compose** (v2+)
- **Node.js 20+** (para frontend)
- **GitHub CLI** (`gh`) — opcional, para pipelines
- **OpenTofu** ou **Terraform** — para IaC homolog/prod
- **k6** — para benchmarks
- **Liquibase** (CLI) — opcional, roda via app

### 1. Subir infraestrutura local

```bash
# Clona o repo
git clone https://github.com/GoisEduardo/estudos-dotnet-fullstack.git
cd estudos-dotnet-fullstack

# Sobe: Postgres (app), Redis, Keycloak, OpenBao, Postgres Observabilidade
docker compose -f infra/docker-compose.yml up -d

# Verifica saúde
docker compose -f infra/docker-compose.yml ps
curl http://localhost:5000/api/v1/health
```

### 2. Configurar segredos (OpenBao)

```bash
# Inicializa OpenBao (primeira vez)
docker exec -it openbao bao operator init -key-shares=1 -key-threshold=1
# Guarde a unseal key e root token

# Faz unseal
docker exec -it openbao bao operator unseal <UNSEAL_KEY>

# Habilita KV v2 e AppRole
docker exec -it openbao bao secrets enable -path=secret kv-v2
docker exec -it openbao bao auth enable approle

# Cria role para a app
docker exec -it openbao bao write auth/approle/role/mentor-app \
    token_ttl=1h \
    token_max_ttl=4h \
    secret_id_ttl=1h
```

### 3. Rodar a API (.NET)

```bash
cd src/Api

# Configura variáveis (ou usa .env)
export DB_URL="jdbc:postgresql://localhost:5432/mentor_app"
export DB_USER="mentor"
export DB_PASSWORD="$(docker exec -it openbao bao read -field=password secret/data/mentor/dev/postgres)"
export LIQUIBASE_CONTEXTS="dev"
export KEYCLOAK_URL="http://localhost:8080"
export REDIS_URL="localhost:6379"

# Roda (aplica migrations Liquibase no startup + sobe API)
dotnet run
```

### 4. Rodar o Frontend (Vue 3)

```bash
cd frontend

# Instala dependências
npm ci

# Configura .env.local
echo "VITE_API_BASE_URL=http://localhost:5000/api/v1
VITE_KEYCLOAK_URL=http://localhost:8080
VITE_KEYCLOAK_REALM=mentor-estudos
VITE_KEYCLOAK_CLIENT_ID=mentor-frontend" > .env.local

# Roda em dev
npm run dev
# Abre http://localhost:5173
```

### 5. Rodar testes

```bash
# Testes unitários + integração (Testcontainers)
dotnet test

# Apenas integração (requer Docker)
dotnet test --filter "Category=Integration"

# Benchmarks k6 (requer API rodando)
k6 run benchmarks/auth-benchmark.js
k6 run benchmarks/cache-benchmark.js
k6 run benchmarks/queue-benchmark.js
k6 run benchmarks/rag-benchmark.js
```

---

## Estrutura do Projeto

```
estudos-dotnet-fullstack/
├── .github/
│   └── workflows/           # CI/CD pipelines (ci, docker, cd-homolog, cd-prod, frontend-*)
├── benchmarks/              # Scripts k6 + resultados
│   ├── auth-benchmark.js
│   ├── cache-benchmark.js
│   ├── queue-benchmark.js
│   ├── rag-benchmark.js
│   ├── broker-comparison.js
│   ├── load-test.js
│   └── results/
├── changelog/               # Liquibase YAML migrations
│   ├── main.yaml
│   └── changes/
│       ├── 001-criar-tabela-auth-audit.yaml
│       ├── 002-criar-particao-auth-audit.yaml
│       └── ...
├── docs/
│   ├── adr/                 # Architecture Decision Records
│   │   ├── 0001-estrutura-camadas-versionamento-api.md
│   │   ├── 0002-ci-cd-estrategia.md
│   │   ├── 0003-observabilidade-postgres-dedicado.md
│   │   ├── 0004-database-migrations-liquibase-yaml.md
│   │   └── ...
│   ├── database/
│   │   └── migrations.md
│   ├── runbooks/
│   │   ├── deploy.md
│   │   ├── rollback.md
│   │   ├── switch-broker.md
│   │   ├── rotate-secrets.md
│   │   ├── scale.md
│   │   └── incident-investigation.md
│   ├── presentation/
│   │   └── final.pdf
│   └── slos.md
├── eval/                    # Golden set RAG
│   ├── golden-set-v1.json
│   ├── baseline-v1.md
│   └── rag-eval.py
├── frontend/                # Vue 3 + Vuetify + Pinia
│   ├── src/
│   │   ├── views/           # ProgressoView, CorrecaoView, TutorView
│   │   ├── stores/          # Pinia: auth, progresso, correcao, tutor
│   │   ├── components/      # CursoCard, IndicadorChart, CorrecaoResultRenderer
│   │   ├── composables/     # useAuth, useApi, useStreaming
│   │   └── router/
│   ├── tests/
│   │   ├── unit/            # Vitest
│   │   └── e2e/             # Playwright
│   ├── pact/                # Consumer contract tests
│   └── Dockerfile
├── infra/
│   ├── docker-compose.yml   # Dev local (5 serviços)
│   ├── keycloak/
│   │   └── realm-export.json
│   └── tofu/                # OpenTofu/Terraform
│       ├── modules/
│       │   ├── vpc/
│       │   ├── postgres/
│       │   ├── redis/
│       │   ├── keycloak/
│       │   ├── openbao/
│       │   └── container-apps/
│       └── environments/
│           ├── dev/
│           ├── homolog/
│           └── prod/
├── src/
│   ├── Api/                 # Minimal API .NET 10
│   │   ├── Program.cs
│   │   ├── Extensions/      # AddAuth, AddCache, AddQueue, AddRAG, AddObservability
│   │   ├── Endpoints/       # Health, Progresso, Correcao, Tutor
│   │   ├── Middleware/      # CorrelationId, ExceptionHandling, Auth
│   │   ├── Services/        # CacheService, TokenService, QueueService, RagService
│   │   ├── Workers/         # CorrecaoWorker
│   │   └── Contracts/       # IChatClient, IFilaMensagens, ICacheService
│   ├── Domain/              # Entidades, Value Objects, Events
│   ├── Application/         # Use Cases, DTOs, Interfaces
│   ├── Infrastructure/      # Implementações: Postgres, Redis, RabbitMQ, SQS, OpenBao, Keycloak
│   └── Tests/               # Unit + Integration (Testcontainers)
│       ├── ArchitectureTests/
│       ├── ContractTests/
│       └── Integration/
└── PLANO.md                 # Plano de 14 semanas (este documento)
```

---

## Migrations (Liquibase)

### Criar novo changeset

```bash
# Arquivo: changelog/changes/XXX-descricao-kebab-case.yaml
# Seguir naming: {numero:03d}-{acao}-{entidade}.yaml
# Ex: 015-adicionar-coluna-status-correcoes.yaml
```

**Template obrigatório:**

```yaml
databaseChangeLog:
  - changeSet:
      id: "XXX-acao-entidade"
      author: "seu-usuario"
      labels: "schema|data|index|constraint"
      contexts: "dev,homolog,prod"
      comment: "Descrição clara do que faz"
      changes:
        - createTable|addColumn|createIndex|sql|loadData:
            # ... definição
      rollback:
        - dropTable|dropColumn|dropIndex|sql:
            # ... rollback EXPLÍCITO obrigatório
```

### Comandos úteis

```bash
# Validar changelog
liquibase validate

# Aplicar (dev)
liquibase --contexts=dev update

# Rollback 1 changeset
liquibase rollbackCount 1

# Ver status
liquibase status --verbose

# Gerar SQL (para revisão)
liquibase updateSQL > migration.sql
```

---

## CI/CD

### Pipelines

| Workflow | Trigger | Ambiente |
|----------|---------|----------|
| `ci.yml` | PR / push main | — (build + test) |
| `docker.yml` | Push main + tag | ghcr.io (multi-arch) |
| `cd-homolog.yml` | Push main | Homolog (auto) |
| `cd-prod.yml` | Manual (approval) | Prod (canary 10%) |
| `frontend-ci.yml` | PR / push main | — |
| `frontend-docker.yml` | Push main | ghcr.io |
| `frontend-cd.yml` | Push main / manual | Dev/Homolog/Prod |

### Branch Protection (main)

- ✅ Require PR reviews (1)
- ✅ Require status checks: `ci`, `docker`
- ✅ Require linear history
- ✅ No force push

---

## Observabilidade

### Endpoints

| Componente | Health | Metrics | Traces |
|------------|--------|---------|--------|
| API | `GET /api/v1/health` | `/metrics` (Prometheus) | OTLP → Collector |
| Worker | — | `/metrics` | OTLP → Collector |
| Frontend | `/health` (NGINX) | `/metrics` (web-vitals) | OTLP Web → Collector |

### Dashboards Grafana (provisionados)

- **Overview**: RED metrics por endpoint
- **Cache**: Hit rate, latência L1/L2, memória Redis
- **Queue**: Lag, throughput, DLQ rate, worker latency
- **RAG**: TTFT, throughput, NDCG@10, token usage
- **Frontend**: LCP, FID, CLS, JS errors, route changes
- **Business**: Correções/dia, perguntas tutor/dia, usuários ativos

### SLOs

| SLI | SLO | Error Budget |
|-----|-----|--------------|
| API Latency (P99) | < 500ms | 99.9% |
| API Availability | 99.9% | — |
| Cache Hit Rate | > 80% | — |
| Queue Processing (P99) | < 30s | — |
| RAG TTFT (P99) | < 2s | — |

### Alertas (Prometheus Alertmanager)

- `HighErrorBudgetBurn` (multi-window burn rate)
- `ErrorRateSpike` (> 1% 5xx em 5min)
- `QueueLagHigh` (> 5min)
- `DLQGrowth` (> 10/hora)
- `ResourcePressure` (memória > 85%)

---

## Testes

### Pirâmide

```
         ████████
       ████████████     Contract Tests (Pact, IChatClient, IFilaMensagens)
     ████████████████   Integration Tests (Testcontainers: Postgres, Redis, Keycloak, RabbitMQ, OpenBao)
   ████████████████████ Unit Tests (xUnit, FluentAssertions, Moq)
  ██████████████████████ Architecture Tests (NetArchTest)
```

### Comandos

```bash
# Todos
dotnet test

# Por categoria
dotnet test --filter "Category=Unit"
dotnet test --filter "Category=Integration"
dotnet test --filter "Category=Contract"
dotnet test --filter "Category=Architecture"

# Coverage
dotnet test --collect:"XPlat Code Coverage"
reportgenerator -reports:**/coverage.cobertura.xml -targetdir:coveragereport
```

### Frontend

```bash
cd frontend
npm run test:unit        # Vitest + coverage
npm run test:e2e         # Playwright
npm run test:contract    # Pact consumer tests
```

---

## Prática "Olhos Fechados" (Semanal)

Toda semana, escolha **1 componente** da fase atual:

1. Crie branch `practice/{componente}` (ex: `practice/cache-service`)
2. Implemente **do zero**, sem olhar código anterior
3. Compare com original (`diff` + rode testes)
4. Anote gaps em `docs/practice-log.md`
5. Repita até **3 semanas consecutivas com diff zero**

Componentes sugeridos:
- `ICacheService` (L1+L2, single-flight, versioned keys)
- `CorrecaoWorker` (idempotente, DLQ, webhook)
- `HybridSearchService` (vetor + tsvector, rerank)

---

## Como Contribuir

1. **Issues**: Use o [GitHub Project (Kanban)](https://github.com/users/GoisEduardo/projects) — Backlog → Ready → In Progress → In Review → Testing → Done
2. **Branches**: `feat/{descricao}`, `fix/{descricao}`, `docs/{descricao}`, `practice/{componente}`
3. **Commits**: Conventional Commits (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`, `chore:`)
4. **PRs**: Template obrigatório, CI verde, code review, ADR se decisão arquitetural
5. **ADRs**: Toda decisão significativa → `docs/adr/NNNN-titulo-kebab-case.md` (template MADR)

---

## Roadmap (14 Semanas)

| Semana | Fase | Entrega Principal |
|--------|------|-------------------|
| 1 | 0 - Base | Infra, Health, Obs, CI/CD, IaC, Liquibase |
| 2-3 | 1 - Auth | Keycloak, JWT, Policies, Token Cache |
| 4 | 2 - Segredos | OpenBao KV v2, AppRole, Dynamic Postgres, Rotação |
| 5-6 | 3 - Progresso | Minimal API, Cache L1+L2, Redis Resilience, LLM Decision |
| 7-8 | 4 - Correção Async | IFilaMensagens, RabbitMQ, Worker, DLQ, Webhook, Canary |
| 9 | 5 - 2º Broker | SQS LocalStack, Feature Flags, Benchmark Comparativo |
| 10-11 | 6 - Tutor RAG | Ingestão, pgvector, Busca Híbrida, Streaming SSE, Golden Set |
| 12 | 7 - Qualidade | OTel E2E, Golden Set 50, k6 Load, Grafana SLOs, Alertas, Perf Budget |
| 13 | Buffer | Repetição Deliberada, Runbook, Docs, Apresentação |
| 14 | 8 - Frontend | Vue 3, OIDC, 3 Módulos, Pact, OTel Web |

---

## Licença

MIT — uso livre para estudo, portfólio, referência.

---

## Autor

**Eduardo Gois** — Engenheiro de Software focado em backend .NET, sistemas distribuídos, observabilidade e engenharia de plataforma.

- GitHub: [@GoisEduardo](https://github.com/GoisEduardo)
- LinkedIn: [linkedin.com/in/goiseduardo](https://linkedin.com/in/goiseduardo)

---

> **Nota**: Este é um projeto de **estudo pessoal** para dominar padrões de engenharia backend modernos. Não é um produto comercial. Toda a stack é open source e roda localmente via Docker Compose.