# Mentor de Estudos: plano de 14 semanas (12 + 1 buffer + 1 frontend)

Projeto pessoal de estudo de back end .NET 10. Ritmo: 1 hora por dia.
Espelha três serviços genéricos: **ServicoLeituraCache** (leitura e cache), **ServicoRAG** (RAG) e **ServicoFilaIA** (fila e correção com IA).
**Objetivo**: dominar cada componente a ponto de implementar "de olhos fechados" — repetição deliberada até automatismo.
**Princípio**: 100% open source (ferramentas, infra, libs). Sem vendor lock-in.

## Decisões em aberto
- [ ] LLM: decidir até a semana 6. Até lá, usar implementação falsa atrás de `IChatClient` (`Microsoft.Extensions.AI`).
  - Critérios: custo/1k tokens, latência P99, suporte a JSON schema, streaming, disponibilidade local (Ollama/LM Studio).
- [x] Fila: RabbitMQ primeiro (sem. 7-8), SQS via LocalStack depois (sem. 9), atrás da interface `IFilaMensagens`.
- [x] .NET 10.
- [ ] Versionamento de API: `v1` desde o início (`/api/v1/...`).
- [ ] CI/CD: GitHub Actions (dev → homolog → prod) com infra as code (Terraform/OpenTofu).
- [ ] Banco de observabilidade: PostgreSQL dedicado para errors/exceptions + queries de auditoria.
- [ ] Frontend (semana 14): Vue 3 + Vuetify + Pinia + Vite, consumindo a API versionada.
- [x] **Database Migrations**: Liquibase com YAML (changelog versionado), zero inserts diretos no banco — tudo via código rastreável.

## Sessão de 1 hora
| Min | Atividade |
|---|---|
| 0-5 | Escrever de memória o que lembra da sessão anterior |
| 5-45 | Construir: teste vermelho, código, verde |
| 45-55 | Anotar 3 linhas: o que fiz, o que errei, o que aprendi |
| 55-60 | Deixar o próximo passo escrito (teste vermelho já criado) |

Dia ruim (20-30 min): ler uma classe do trabalho e explicar em voz alta, escrever um teste para código existente ou revisar anotações.

## Critérios de "Pronto" por Fase
Cada fase só está completa quando:
- [ ] Todos os checkboxes marcados
- [ ] Testes de integração passando (Testcontainers)
- [ ] ADR escrito e revisado
- [ ] Micro-benchmark k6 rodado (latência P99, throughput) — comparar com baseline
- [ ] Conseguir explicar a implementação em voz alta sem olhar o código

## Semanas

### Semana 1: Fase 0, base
- [ ] `docker compose -f infra/docker-compose.yml up -d` sobe Postgres (app), Redis, Keycloak, OpenBao, **Postgres Observabilidade** (errors/exceptions + auditoria)
- [ ] `GET /api/v1/health` na Api (versionado desde o início)
- [ ] Serilog com saída JSON e correlation id
- [ ] OpenTelemetry básico: traces HTTP + correlation-id middleware
- [ ] ArchitectureTests (NetArchTest ou ArchUnitNET) protegendo as camadas
- [ ] Contract tests para `IChatClient` e `IFilaMensagens` (fake implementations)
- [ ] **CI/CD**: GitHub Actions pipeline inicial (build → test → docker build → push ghcr.io)
- [ ] **Infra as Code**: OpenTofu/Terraform para provisionar dev (local via compose), homolog, prod
- [ ] **Liquibase YAML**: setup inicial (`liquibase.yml`, `changelog/main.yaml`, `changelog/changes/`) + `update` no startup + rollback testado
- [ ] Primeiro ADR: estrutura de camadas + versionamento de API + estratégia CI/CD + observabilidade DB + **database migrations strategy**

### Semanas 2-3: Fase 1, autenticação
- [ ] Realm e clients no Keycloak (usuário aluno e client de serviço)
- [ ] API valida JWT (OIDC) e expõe policies por papel
- [ ] Fluxo `client_credentials` com cache do token e `SemaphoreSlim`
- [ ] Teste: aluno A recebe 403 ao pedir dados do aluno B
- [ ] Observabilidade: traces no fluxo de autenticação + logs estruturados + **erros/exceptions no Postgres Observabilidade**
- [ ] Micro-benchmark k6: latência de validação JWT (P99 < 50ms)
- [ ] **Pipeline dev → homolog**: deploy automático em homolog após merge em main
- [ ] **Liquibase**: changelogs para tabelas de auditoria auth (`auth_audit`, `logs_auth`) + `update` no CI
- [ ] ADR: autorização por recurso + estratégia de cache de token + error logging

### Semana 4: Fase 2, segredos
- [ ] Segredos lidos do OpenBao (KV v2) como provider de configuração
- [ ] AppRole em vez de token fixo
- [ ] Senha dinâmica do Postgres (database secrets engine)
- [ ] Rotação de senha: conexões existentes não quebram (pool + retry)
- [ ] Observabilidade: traces na leitura de segredos + métricas de rotação + **auditoria de acesso a segredos no Postgres Observabilidade**
- [ ] **Pipeline: promoção homolog → prod manual (approval gate)**
- [ ] **Liquibase**: changelog para tabela `secrets_audit` (particionada mensal) + índices
- [ ] ADR: onde ficam segredos, rotação e por quê + estratégia de ambientes

### Semanas 5-6: Fase 3, Progresso
- [ ] Minimal API de leitura (cursos, indicadores) com `ApiResponse` e `ProblemDetails` sem vazar exceção
- [ ] Cache L1 (memória) + L2 (Redis) com single-flight e chave versionada
- [ ] Redis fora do ar não derruba a requisição (captura de timeout e conexão)
- [ ] Testes de integração com Testcontainers
- [ ] Contract tests: `IChatClient` (fake + provider real escolhido)
- [ ] Micro-benchmark k6: cache hit/miss, latência P99 < 100ms
- [ ] Decisão do LLM tomada ao fim da semana 6 (critérios: custo/1k tokens, latência P99, JSON schema, streaming, local)
- [ ] **Observabilidade: métricas de cache (hit/miss/latência) no Postgres Observabilidade**
- [ ] **Pipeline: testes de integração rodando em homolog antes de promover**
- [ ] **Liquibase**: changelogs para `cursos`, `indicadores`, `cache_metrics` (particionada) + seed data via changeset
- [ ] ADR: estratégia de cache dois níveis + escolha do LLM + métricas de observabilidade

### Semanas 7-8: Fase 4, correção assíncrona
- [ ] `IFilaMensagens` + adaptador RabbitMQ
- [ ] `POST /api/v1/correcoes` grava a questão e publica na fila
- [ ] Worker grava o resultado antes do webhook; deleta a mensagem só no fim; idempotente
- [ ] DLQ com retentativas limitadas (max 3, backoff exponencial)
- [ ] Saída do LLM em JSON schema (validado)
- [ ] Webhook: HMAC + allowlist + timestamp anti-replay (5 min) + validação TLS do destino
- [ ] Log sem corpo do aluno (apenas correlation-id + metadata)
- [ ] Contract tests: `IFilaMensagens` (RabbitMQ + fake)
- [ ] Micro-benchmark k6: throughput fila, latência worker P99
- [ ] **Observabilidade: métricas de fila (lag, throughput, DLQ rate) + traces worker → LLM no Postgres Observabilidade**
- [ ] **Pipeline: canary deploy em prod (10% tráfego) com rollback automático em erro rate > 1%**
- [ ] **Liquibase**: changelogs para `correcoes`, `queue_metrics`, `worker_traces` + JSON schema validation constraint
- [ ] ADR: idempotência, DLQ, segurança do webhook + estratégia de deploy

### Semana 9: Fase 5, segundo broker
- [ ] Adaptador SQS (LocalStack) com a mesma regra de negócio
- [ ] Troca por configuração (feature flag ou env var)
- [ ] Contract tests: `IFilaMensagens` roda contra RabbitMQ, SQS e fake
- [ ] Micro-benchmark k6: comparação RabbitMQ vs SQS (latência, throughput, custo)
- [ ] **Observabilidade: métricas comparativas por broker no Postgres Observabilidade**
- [ ] **Pipeline: feature flag controla broker ativo por ambiente (dev=RabbitMQ, homolog=SQS, prod=config)**
- [ ] **Liquibase**: changelog para tabela `feature_flags` (se não usar Unleash/Flagd externo)
- [ ] ADR comparando RabbitMQ e SQS (entrega, ordem, DLQ, custo, operação, vendor lock-in) + feature flags

### Semanas 10-11: Fase 6, Tutor RAG
- [ ] Ingestão: texto, chunking, embeddings, pgvector
- [ ] Busca híbrida (vetor + `tsvector`)
- [ ] Classificador de pergunta
- [ ] Resposta em streaming SSE (Server-Sent Events)
- [ ] Contexto da conversa buscado uma vez por pergunta
- [ ] Contract tests: `IChatClient` streaming + embeddings
- [ ] Micro-benchmark k6: latência primeira token (TTFT) P99, throughput
- [ ] Conjunto dourado inicial: 20 perguntas com respostas esperadas
- [ ] **Observabilidade: traces RAG (retrieval + generation), métricas de qualidade (NDCG@10) no Postgres Observabilidade**
- [ ] **Pipeline: testes de qualidade (golden set) como gate de deploy em homolog**
- [ ] **Liquibase**: changelogs para `document_chunks` (pgvector + HNSW index), `conversations`, `messages`, `rag_traces`, `rag_quality` + `golden_set` seed
- [ ] ADR: estratégia de chunking + classificação de pergunta + avaliação contínua

### Semana 12: Fase 7, qualidade
- [ ] OpenTelemetry completo: trace HTTP → cache → fila → LLM (end-to-end)
- [ ] Conjunto dourado: 50 perguntas com NDCG@10 e MRR
- [ ] Teste de carga k6: cenários realistas (pico, sustentado, stress)
- [ ] Dashboards Grafana: latência P50/P99, error rate, throughput por endpoint + **SLOs definidos (ex: 99.9% requests < 500ms)**
- [ ] **Observabilidade: alertas (Prometheus Alertmanager) → webhook/email para SLO breach**
- [ ] **Pipeline: performance budget no CI (falha se P99 regressa > 10%)**
- [ ] **Liquibase**: changelogs para `slo_definitions`, `alert_rules`, `error_budget_burn` (se persistir no banco)
- [ ] ADR final: o que aprendi, o que faria diferente, decisões técnicas principais + SLOs

### Semana 13: Buffer / Polimento (reserva)
- [ ] Completar qualquer fase atrasada
- [ ] Repetição deliberada: reimplementar 3 componentes "de olhos fechados"
- [ ] Documentação viva: README, ADRs organizados em `docs/adr/`, diagramas (Mermaid/PlantUML)
- [ ] Apresentação final (15 min): demo + lições aprendidas
- [ ] **Runbook operacional: como fazer deploy, rollback, trocar broker, rotacionar segredos, escalar**

### Semana 14: Fase 8, Frontend (Vue 3 + Vuetify + Pinia)
- [ ] Projeto Vite + Vue 3 + TypeScript + Vuetify 3 + Pinia + Vue Router
- [ ] Autenticação OIDC (Keycloak) via `@auth0/auth0-vue` ou `vue-oidc-client`
- [ ] Layout base: navegação, theme dark/light, responsivo
- [ ] **Módulo Progresso**: listagem cursos, indicadores, cache-aware (loading states, error boundaries)
- [ ] **Módulo Correção**: submit questão, polling/WebSocket para status, exibição resultado (JSON schema renderizado)
- [ ] **Módulo Tutor RAG**: chat streaming SSE, histórico conversa, fontes citadas
- [ ] **Observabilidade frontend**: OpenTelemetry Web (traces navegação, erros JS, Web Vitals) → Postgres Observabilidade
- [ ] **Pipeline frontend**: build → test (Vitest + Playwright) → docker build → deploy (NGINX static) dev/homolog/prod
- [ ] **Contract tests frontend-backend**: Pact ou similar para validar API `v1`
- [ ] **Liquibase**: changelogs para `frontend_traces`, `frontend_errors`, `web_vitals` (particionadas por mês)
- [ ] ADR: decisões de arquitetura frontend (state management, streaming, auth, observabilidade)

## Revisão de domingo (15 min)
Releia as anotações da semana e escolha as 3 coisas da próxima.
- [ ] Verificar se micro-benchmarks rodaram
- [ ] Confirmar ADRs atualizados
- [ ] Identificar 1 coisa para automatizar/praticar até dominar

## Comparar com o trabalho (1 vez por semana)
| Tema | Onde ver no serviço real |
|---|---|
| Token com cache | `servico-progresso-estudante` → `TokenAdapter` |
| Cache dois níveis | `servico-progresso-estudante` → `CacheDoisNiveisAdapter` |
| Gateway de LLM | `servico-prova-correcao` → `LiteLlmGateway` |
| Worker de fila | `servico-prova-correcao` → `RealizarCorrecaoConsumer/Worker.cs` |
| RAG e stream | `servico-copilot-chat` → `EnviarPerguntaParaGenAIUsandoStreamUseCase` |
| Observabilidade | `servico-progresso-estudante` → `Program.cs` (OpenTelemetry setup) |
| Segredos dinâmicos | `infra/` → scripts de rotação OpenBao |
| CI/CD | `infra/` → pipelines GitHub Actions / Terraform |
| Frontend | `frontend-*` repos → Vue + Vuetify + Pinia patterns |

## Ideias adicionais para evoluir depois
- [ ] **Chaos Engineering**: LitmusChaos/Gremlin em homolog (matar pod, latency injection, network partition)
- [ ] **Feature Flags avançado**: Unleash ou Flagd para rollout progressivo, kill switches
- [ ] **API Gateway**: Kong/Traefik/Ocelot para rate limiting, auth centralizado, transformação
- [ ] **Service Mesh**: Linkerd/Istio (mTLS, retries, observabilidade automática) — se for para k8s
- [ ] **Liquibase avançado**: snapshot/rollback automático no CI, drift detection, per-environment contexts
- [ ] **Backup/Restore drill**: teste trimestral de restore do Postgres Observabilidade + app DB
- [ ] **Cost tracking**: OpenCost (k8s) ou tagging AWS/GCP + dashboard custo por serviço/ambiente
- [ ] **Security scanning**: Trivy/Snyk no CI (container, deps, IaC), SAST (Semgrep/CodeQL)
- [ ] **Documentação auto**: OpenAPI/Swagger gerado + Scalar/Redoc UI + `dotnet run --project docs`

## Prática de "Olhos Fechados" (semanal, 15 min extra)
Escolha 1 componente da fase atual e:
1. Implemente do zero sem olhar o código anterior
2. Compare com a versão original
3. Anote diferenças e gaps de entendimento
4. Repita até zerar diferenças por 3 semanas consecutivas
