# Checkpoint — Estado Atual do Projeto

**Data:** 2026-12-05
**Semana Atual:** 1 (Fase 0: Base)
**Próxima Issue:** #13 — Liquibase Config + 2 Changesets

---

## ✅ Concluído (Semana 1.1 - Issue #12)

### Infraestrutura 100% Funcional
| Serviço | Porta Host → Container | Status | Health Check |
|---------|------------------------|--------|--------------|
| postgres-app | 5433 → 5432 | ✅ Healthy | `pg_isready -U estudos -d estudos` |
| redis | 6379 → 6379 | ✅ Healthy | `redis-cli ping` |
| keycloak | 8080 → 8080 | ✅ Healthy | `wget --spider http://localhost:8080/health/ready` |
| vault | 8200/8201 → 8200/8201 | ✅ Healthy | `wget -qO- http://0.0.0.0:8200/v1/sys/health \| grep sealed:false` |
| postgres-obs | 5434 → 5432 | ✅ Healthy | `pg_isready -U observabilidade -d observabilidade` |

### Credenciais de Acesso
| Serviço | URL | User | Pass/Token |
|---------|-----|------|------------|
| Keycloak Admin | http://localhost:8080/admin | `admin` | `admin123` |
| Keycloak Realm | http://localhost:8080/realms/estudos | — | — |
| Vault UI | http://localhost:8200/ui | — | `root-token` |
| Postgres App | localhost:5433 | `estudos` | `estudos123` |
| Postgres Obs | localhost:5434 | `observabilidade` | `obs123` |

### Keycloak Configurado
- Realm: `estudos`
- Clients: `api` (confidential, service accounts) + `frontend` (PKCE)
- Roles: `admin`, `user`, `tutor`
- OIDC Discovery: http://localhost:8080/realms/estudos/.well-known/openid-configuration

---

## 📁 Arquivos no Repo (Commitados)

```
estudos-dotnet-fullstack/
├── infra/
│   ├── docker-compose.yml
│   ├── init-scripts/01-extensions.sql
│   └── keycloak/realms/estudos-realm.json
├── docs/study-guide/
│   ├── README.md
│   ├── 01-infraestrutura-docker-compose.md
│   ├── 02-keycloak-oidc.md
│   ├── 03-vault-secrets.md
│   ├── 04-quick-reference.md
│   └── 05-debugging-keycloak-bootstrap.md
├── scripts/
│   ├── create-subissues.ps1
│   └── create-subissues-example.ps1
├── src/Api/ (vazio - próximo)
├── tests/ (vazio)
├── CHANGELOG.md (não existe ainda)
├── PLANO.md
└── README.md
```

---

## 🎯 Próximo Passo Imediato: Semana 1.2 — Issue #13

### Objetivo
Configurar Liquibase YAML e criar 2 changesets iniciais.

### Arquivos a Criar
```
liquibase.yml                              # Config principal (driver, url, changelog-file)
changelog/main.yaml                        # includeAll: changes/
changelog/changes/001-criar-tabela-auth-audit.yaml
changelog/changes/002-criar-particao-auth-audit.yaml
```

### Changeset 1 — Tabela `auth_audit`
```yaml
- changeSet:
    id: 001-criar-tabela-auth-audit
    author: estudos
    changes:
      - createTable:
          tableName: auth_audit
          columns:
            - column: { name: id, type: uuid, defaultValueUUID: true, constraints: { primaryKey: true, nullable: false } }
            - column: { name: user_id, type: uuid, constraints: { nullable: false } }
            - column: { name: action, type: varchar(50), constraints: { nullable: false } }
            - column: { name: ip, type: varchar(45), constraints: { nullable: true } }
            - column: { name: user_agent, type: text, constraints: { nullable: true } }
            - column: { name: created_at, type: timestamptz, defaultValueComputed: now(), constraints: { nullable: false } }
      - createIndex:
          tableName: auth_audit
          columnNames: user_id, created_at
          indexName: idx_auth_audit_user_created
```

### Changeset 2 — Partição Mensal (pg_partman)
```yaml
- changeSet:
    id: 002-criar-particao-auth-audit
    author: estudos
    preConditions:
      - runningAs: { username: "postgres" }  # precisa superuser para pg_partman
    changes:
      - sql:
          sql: |
            CREATE EXTENSION IF NOT EXISTS pg_partman;
            SELECT partman.create_parent('public.auth_audit', 'created_at', 'native', 'monthly');
      - rollback:
          sql: SELECT partman.undo_partition('public.auth_audit');
```

### Config Liquibase (`liquibase.yml`)
```yaml
driver: org.postgresql.Driver
url: jdbc:postgresql://localhost:5433/estudos
username: estudos
password: estudos123
changelog-file: changelog/main.yaml
logLevel: INFO
```

---

## 🔧 Como Retomar

```bash
# 1. Vai para a pasta da infra
cd C:\Projetos\Estudos\estudos-dotnet-fullstack\infra

# 2. Sobe a infra (se não estiver rodando)
docker compose up -d

# 3. Verifica se tudo healthy
docker compose ps

# 4. Cria pasta changelog (se não existir)
mkdir -p ../changelog/changes

# 5. Cria os 4 arquivos acima
# 6. Testa: liquibase update (precisa instalar Liquibase CLI ou usar Docker)
```

### Testar Liquibase (opção Docker)
```bash
docker run --rm --network estudos-network \
  -v C:\Projetos\Estudos\estudos-dotnet-fullstack:/workspace \
  -w /workspace \
  liquibase/liquibase:4.27 \
  --defaultsFile=liquibase.yml update
```

---

## 📋 Issues no GitHub Project #8 (Mentor de Estudos)

| # | Título | Status | Parent |
|---|--------|--------|--------|
| 1 | Semana 1: Base | In Progress | — |
| 12 | 1.1 Infra docker-compose | ✅ Done | 1 |
| 13 | 1.2 Liquibase config + changesets | **Ready** ← PRÓXIMO | 1 |
| 14 | 1.3 API Program.cs + Health | Ready | 1 |
| 15 | 1.4 Observabilidade Serilog + OTel | Ready | 1 |
| 16 | 1.5 CI/CD GitHub Actions | Ready | 1 |
| 2-11 | Semanas 2-14 + Meta | Backlog | — |

---

## 💡 Lições Aprendidas (Fixadas nos Docs)

1. **Keycloak 24.x**: Use `KEYCLOAK_ADMIN` / `KEYCLOAK_ADMIN_PASSWORD` (NÃO `KC_BOOTSTRAP_*`)
2. **Health check UP ≠ funcional**: Teste API direta, CLI oficial, logs de ação específica
3. **`docker compose down -v`**: Essencial para resetar estado de bootstrap
4. **`depends_on: condition: service_healthy`**: Garante ordem correta de inicialização

---

## 🚀 Comando Rápido para Começar Amanhã

```powershell
# No PowerShell, na raiz do projeto
cd C:\Projetos\Estudos\estudos-dotnet-fullstack
code .                           # Abre VS Code
# Cria os 4 arquivos do Liquibase
# Testa com Docker (comando acima)
# Move issue #13 para "In Progress" no Project #8
```

---

**Último commit:** `1ce14c2` — infra: add postgres init scripts and keycloak realm import
**Branch:** `main` (up to date com origin)