# Quick Reference — Credenciais e URLs

## Docker Compose (rodar em `infra/`)
```bash
cd C:\Projetos\Estudos\estudos-dotnet-fullstack\infra
docker compose up -d
docker compose ps
docker compose logs -f keycloak
docker compose down -v
```

## Serviços

| Serviço | URL | User | Pass / Token |
|---------|-----|------|--------------|
| **Keycloak Admin** | http://localhost:8080/admin | `admin` | `admin123` |
| **Keycloak Realm** | http://localhost:8080/realms/estudos | — | — |
| **Keycloak OIDC Discovery** | http://localhost:8080/realms/estudos/.well-known/openid-configuration | — | — |
| **Vault UI** | http://localhost:8200/ui | — | `root-token` |
| **Vault API** | http://localhost:8200/v1/... | — | `root-token` |
| **Postgres App** | localhost:5433 | `estudos` | `estudos123` |
| **Postgres Obs** | localhost:5434 | `observabilidade` | `obs123` |
| **Redis** | localhost:6379 | — | — |

## Keycloak — Clients Configurados

| Client ID | Secret | Flow | Redirect URIs |
|-----------|--------|------|---------------|
| `api` | `api-secret-change-in-production` | Client Credentials + Auth Code | `http://localhost:3000/*`, `http://localhost:5000/*` |
| `frontend` | `frontend-secret-change-in-production` | Auth Code + PKCE | `http://localhost:5173/*`, `http://localhost:3000/*` |

## Keycloak — Roles do Realm
- `admin` — Acesso total
- `user` — Usuário padrão
- `tutor` — Tutor/Instrutor

## Testes Rápidos

### Keycloak Health
```bash
curl http://localhost:8080/health/ready
# {"status":"UP","checks":[{"name":"Keycloak database connections async health check","status":"UP"}]}
```

### Keycloak OIDC Discovery
```bash
curl http://localhost:8080/realms/estudos/.well-known/openid-configuration
```

### Vault Health
```bash
curl http://localhost:8200/v1/sys/health
# {"initialized":true,"sealed":false,"version":"1.15.6",...}
```

### Postgres Conectividade
```bash
docker exec estudos-postgres-app pg_isready -U estudos -d estudos
docker exec estudos-postgres-obs pg_isready -U observabilidade -d observabilidade
```

### Redis
```bash
docker exec estudos-redis redis-cli ping
# PONG
```

## Keycloak — Admin Bootstrap (Importante!)

> **Variáveis corretas (Keycloak 24.x):**
> ```yaml
> KEYCLOAK_ADMIN: admin
> KEYCLOAK_ADMIN_PASSWORD: admin123
> ```
> **NÃO use** `KC_BOOTSTRAP_ADMIN_USER` / `KC_BOOTSTRAP_ADMIN_PASSWORD` — não funcionam no Keycloak 24.x.

## Criar Usuário de Teste no Keycloak

1. Acesse: http://localhost:8080/admin (admin / **admin123**)
2. Realm `estudos` → **Users** → **Create new user**
   - Username: `teste`
   - Email: `teste@exemplo.com`
   - Email verified: **ON**
3. **Credentials** → **Set password**
   - Password: `Teste@123`
   - Temporary: **OFF**
4. **Role Mappings** → **Realm roles** → Assign `user` (e `admin`)

## Pegar Token (Resource Owner Password — só teste)

```bash
curl -X POST http://localhost:8080/realms/estudos/protocol/openid-connect/token \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=password" \
  -d "client_id=api" \
  -d "client_secret=api-secret-change-in-production" \
  -d "username=teste" \
  -d "password=Teste@123"
```

## Decodificar JWT
- Site: https://jwt.io/
- CLI: `dotnet tool install -g jwt-cli` → `jwt decode <token>`

## Troubleshooting Keycloak

| Erro | Provável Causa |
|------|----------------|
| `invalid_client` | Client secret errado (confira no realm JSON) |
| `invalid_grant` | User/pass errado ou user não existe / não tem email verified |
| `redirect_uri_mismatch` | URI não está em `redirectUris` do client |
| `unauthorized` na API | Token expirado / `Authority` ou `Audience` errado no .NET |
| `PKCE required` | Frontend não mandou `code_challenge` / `code_challenge_method=S256` |

## Estrutura de Pastas do Projeto

```
estudos-dotnet-fullstack/
├── docs/
│   └── study-guide/           # ← ESTAMOS AQUI
├── infra/
│   ├── docker-compose.yml
│   ├── liquibase.yml
│   ├── changelog/
│   ├── init-scripts/
│   ├── keycloak/realms/
│   └── openbao/{config,policies}
├── scripts/
│   ├── create-subissues.ps1
│   └── create-subissues-example.ps1
├── src/
│   └── Api/                   # Minimal API (tudo aqui por enquanto)
├── tests/
└── PLANO.md, README.md
```

## Próximos Passos (Semana 1)

| Issue | O que fazer | Arquivos |
|-------|-------------|----------|
| **#13** | Liquibase config + 2 changesets | `liquibase.yml`, `changelog/main.yaml`, `changelog/changes/001-*.yaml`, `002-*.yaml` |
| **#14** | API: Program.cs + Health Check | `src/Api/Api.csproj`, `src/Api/Program.cs` |
| **#15** | Observabilidade: Serilog + OTel | `Program.cs` (extensions) |
| **#16** | CI/CD: GitHub Actions | `.github/workflows/ci.yml`, `cd.yml` |

## Comandos Úteis PowerShell

```powershell
# Alias para docker compose do projeto (coloque no $PROFILE)
function dce { docker compose -f C:\Projetos\Estudos\estudos-dotnet-fullstack\infra\docker-compose.yml @Args }

# Uso:
dce up -d
dce ps
dce logs -f keycloak
dce down -v
```