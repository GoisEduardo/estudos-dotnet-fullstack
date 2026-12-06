# Infraestrutura — Docker Compose

## Visão Geral
Arquivo: `infra/docker-compose.yml`

Sobe 5 containers isolados na network `estudos-network`:
- **postgres-app** (5433→5432) — Banco da aplicação
- **redis** (6379) — Cache L1/L2
- **keycloak** (8080) — Identity Provider (OIDC)
- **vault** (8200/8201) — Secrets Manager (HashiCorp Vault em modo dev)
- **postgres-observabilidade** (5434→5432) — Traces, metrics, logs

## Conceitos Chave

### Health Checks
Cada serviço tem `healthcheck` para o Docker saber se está **healthy** (não só "up").
```yaml
healthcheck:
  test: ["CMD-SHELL", "pg_isready -U estudos -d estudos"]
  interval: 10s
  timeout: 5s
  retries: 5
  start_period: 10s
```

### Depends On com Condição
Keycloak só sobe **depois** que Postgres estiver **healthy**:
```yaml
depends_on:
  postgres-app:
    condition: service_healthy
```

### Volumes Persistentes
Dados sobrevivem a `docker compose down -v`:
```yaml
volumes:
  - postgres-app-data:/var/lib/postgresql/data
```

### Init Scripts (Postgres)
O entrypoint oficial do Postgres roda automaticamente `.sql` em `/docker-entrypoint-initdb.d/` na **primeira inicialização**.
```yaml
volumes:
  - ./init-scripts:/docker-entrypoint-initdb.d:ro
```

## Problemas Resolvidos

| Problema | Solução |
|----------|---------|
| Porta 5432 ocupada no host | Mapeei para 5433/5434 |
| `pg_partman` não existe no Alpine | Removi do init script |
| `ALTER SYSTEM` falha | Precisa `shared_preload_libraries` — removi |
| Keycloak import falha (campo `roles` inválido) | Removi `roles` do client no JSON |
| Vault unhealthy (curl não existe) | Troquei por `wget` + grep no JSON |
| Keycloak health check (curl não existe) | Troquei por `wget --spider` + `start_period: 60s` |

## Como Testar
```bash
cd infra
docker compose up -d
docker compose ps                    # Todos "healthy"
docker compose logs -f keycloak      # Logs em tempo real

# Testes de conectividade
docker exec estudos-postgres-app pg_isready -U estudos -d estudos
docker exec estudos-redis redis-cli ping
curl http://localhost:8080/health/ready
curl http://localhost:8080/realms/estudos/.well-known/openid-configuration
curl http://localhost:8200/v1/sys/health
```