# Study Guide — Estudos .NET Fullstack

Guia de estudos organizado por tópico para acompanhar o projeto de 14 semanas.

## Índice

| Arquivo | Tópico | Tempo Est. |
|---------|--------|------------|
| [01-infraestrutura-docker-compose.md](01-infraestrutura-docker-compose.md) | Docker Compose, health checks, volumes, init scripts, troubleshooting | 30 min |
| [02-keycloak-oidc.md](02-keycloak-oidc.md) | Keycloak, OIDC, tokens, flows, validação JWT no .NET, admin console | 60 min |
| [03-vault-secrets.md](03-vault-secrets.md) | Vault (OpenBao), engines (KV, Database, PKI, Transit), auth methods, policies | 60 min |
| [04-quick-reference.md](04-quick-reference.md) | Credenciais, URLs, comandos rápidos, troubleshooting | 10 min |

## Ordem Sugerida de Leitura

1. **04-quick-reference.md** — Tenha à mão enquanto mexe na infra
2. **01-infraestrutura-docker-compose.md** — Entenda o que subiu e por que
3. **02-keycloak-oidc.md** — Core da autenticação (Semana 2-3)
4. **03-vault-secrets.md** — Core de segredos (Semana 4)

## Como Usar

- Leia **antes** de implementar a semana correspondente
- Consulte o **Quick Reference** para credenciais e comandos
- Faça os **testes práticos** sugeridos em cada doc
- Anote dúvidas e traga para discussão

## Credenciais Rápidas (Não Decore — Consulte o Quick Reference)

| Serviço | User | Pass/Token |
|---------|------|------------|
| Keycloak Admin | `admin` | `admin123` |
| Vault UI | — | `root-token` |
| Postgres App | `estudos` | `estudos123` |
| Postgres Obs | `observabilidade` | `obs123` |

## Keycloak — Senha do Admin

> **A senha é `admin123`, NÃO `123`.**
>
> Configurada no `docker-compose.yml`:
> ```yaml
> KC_BOOTSTRAP_ADMIN_USER: admin
> KC_BOOTSTRAP_ADMIN_PASSWORD: admin123
> ```

## Próximos Docs (Conforme Semanas)

| Semana | Tópico | Arquivo Futuro |
|--------|--------|----------------|
| 1.2 | Liquibase YAML Migrations | `05-liquibase-migrations.md` |
| 1.3 | Minimal API + Health Checks | `06-minimal-api-health.md` |
| 1.4 | Serilog + OpenTelemetry | `07-observability-otel.md` |
| 1.5 | GitHub Actions CI/CD | `08-github-actions-cicd.md` |
| 2-3 | Keycloak Deep Dive + JWT Validation | `09-keycloak-dotnet-integration.md` |
| 4 | Vault Integration (.NET) | `10-vault-dotnet-integration.md` |
| 5-6 | Cache L1/L2, Redis Resilience | `11-cache-resilience.md` |
| 7-8 | RabbitMQ, Workers, DLQ | `12-messaging-rabbitmq.md` |
| 9 | SQS LocalStack, Feature Flags | `13-sqs-feature-flags.md` |
| 10-11 | RAG, pgvector, Hybrid Search | `14-rag-pgvector.md` |
| 12 | k6, Grafana, SLOs | `15-load-testing-slos.md` |
| 13 | Runbook, Documentação Viva | `16-runbook-docs.md` |
| 14 | Vue 3 + Vuetify + Pinia + Pact | `17-frontend-vue-pact.md` |
| Debug | Keycloak Bootstrap Debug Process | `05-debugging-keycloak-bootstrap.md` |

---

**Dica**: Abra os `.md` no VS Code (`Ctrl+Shift+V` para preview) ou no GitHub.