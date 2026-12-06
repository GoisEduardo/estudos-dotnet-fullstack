# Vault (OpenBao) — Secrets Manager

## O que é
**HashiCorp Vault** (usamos como substituto do OpenBao que não tem imagem Docker oficial) = **API centralizada de segredos** com:
- Armazenamento criptografado
- Controle de acesso fino (policies)
- Auditoria completa
- Rotação automática
- Credenciais dinâmicas

> **Não é "frontend para senhas"** — é backend que aplicações consultam via API.

## Arquitetura

```
┌─────────────┐     API (token)      ┌─────────────┐
│  Aplicação  │ ◄──────────────────► │   Vault     │
│  (.NET)     │   Lease + Renewal    │  (Engine)   │
└─────────────┘                      └─────────────┘
        │                                    │
        │                                    ├─► KV v2 (chave/valor versionado)
        │                                    ├─► Database (credenciais dinâmicas)
        │                                    ├─► PKI (certificados TLS)
        │                                    └─► Transit (criptografia as a service)
        ▼
┌─────────────┐
│  Audit Log  │  (quem leu o quê, quando)
└─────────────┘
```

## Engines (Secrets Engines)

| Engine | Para que serve | Exemplo |
|--------|----------------|---------|
| **KV v2** | Secrets estáticos versionados | `secret/api/sql-connection`, `secret/api/stripe-key` |
| **Database** | Credenciais **dinâmicas** (temporárias, rotacionadas) | Postgres: cria user `ro_abc123` válido por 1h |
| **PKI** | Certificados TLS de curta duração | mTLS entre serviços |
| **Transit** | Criptografia/descriptografia sem guardar chave na app | Criptografar PII (CPF, cartão) |

## Auth Methods (Como a app autentica no Vault)

| Method | Uso | Como funciona |
|--------|-----|---------------|
| **AppRole** | Aplicações (machine-to-machine) | `role_id` + `secret_id` → token |
| **Kubernetes** | Pods no K8s | ServiceAccount JWT → token |
| **OIDC/JWT** | Humanos / CI/CD | Token Keycloak/GitHub → token |
| **Userpass** | Humanos (dev) | Username/password → token |
| **Token** | Root / emergência | Token direto (root-token) |

## Modo Dev vs Produção

| | Dev (`-dev`) | Produção |
|--|--------------|----------|
| Storage | **Em memória** (perde ao restart) | Raft / Consul / PostgreSQL |
| Unseal | **Auto-unseal** (root token fixo) | Shamir (3/5 keys) ou HSM/KMS |
| Auth | Root token fixo (`root-token`) | AppRole, OIDC, Kubernetes, LDAP |
| UI | Tem (`http://localhost:8200/ui`) | Tem, mas acesso restrito |
| TLS | Desabilitado | Obrigatório (auto-TLS ou certs) |

## Nossa Configuração Atual

```yaml
# docker-compose.yml
vault:
  image: hashicorp/vault:1.15
  command: server -dev -dev-root-token-id="root-token" -dev-listen-address="0.0.0.0:8200"
  environment:
    VAULT_DEV_ROOT_TOKEN_ID: root-token
    VAULT_DEV_LISTEN_ADDRESS: 0.0.0.0:8200
  ports:
    - "8200:8200"   # API
    - "8201:8201"   # Cluster
```

- **UI**: `http://localhost:8200/ui` → token: `root-token`
- **API**: `http://localhost:8200/v1/...`
- **Health**: `http://localhost:8200/v1/sys/health`

## Comandos Básicos (CLI)

```bash
# Login
export VAULT_ADDR=http://localhost:8200
export VAULT_TOKEN=root-token

# KV v2 - Enable
vault secrets enable -path=secret kv-v2

# KV v2 - Write (versionado)
vault kv put secret/api/sql-connection connection_string="Host=postgres-app;Database=estudos;Username=estudos;Password=estudos123"

# KV v2 - Read (latest)
vault kv get secret/api/sql-connection

# KV v2 - Read versão específica
vault kv get -version=1 secret/api/sql-connection

# KV v2 - List versions
vault kv metadata get secret/api/sql-connection

# Database Engine - Enable
vault secrets enable database

# Database Engine - Configure Postgres
vault write database/config/estudos \
    plugin_name=postgresql-database-plugin \
    allowed_roles="readonly" \
    connection_url="postgresql://{{username}}:{{password}}@postgres-app:5432/estudos" \
    username="estudos" \
    password="estudos123"

# Database Engine - Create Role (credencial dinâmica)
vault write database/roles/readonly \
    db_name=estudos \
    creation_statements="CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";" \
    default_ttl="1h" \
    max_ttl="24h"

# Gerar credencial dinâmica
vault read database/creds/readonly
# Retorna: username, password, lease_id, lease_duration
```

## Integração .NET (Semana 4)

```csharp
// Program.cs
builder.Services.AddSingleton<VaultClient>(sp =>
{
    var config = new VaultClientSettings("http://localhost:8200", "root-token"); // Dev
    return new VaultClient(config);
});

// Uso no startup
var vault = sp.GetRequiredService<VaultClient>();
var secret = await vault.V1.Secrets.KeyValue.V2.ReadSecretAsync("api/sql-connection", mountPoint: "secret");
var connStr = secret.Data.Data["connection_string"].ToString();
```

## Policies (RBAC)

```hcl
# policy: api-readonly.hcl
path "secret/data/api/*" {
  capabilities = ["read", "list"]
}

path "database/creds/readonly" {
  capabilities = ["read"]
}

# Aplicar
vault policy write api-readonly api-readonly.hcl

# Associar ao AppRole
vault write auth/approle/role/api-role \
    token_policies="api-readonly" \
    token_ttl=1h \
    token_max_ttl=4h
```

## UI — O que Dá para Fazer

`http://localhost:8200/ui` (token: `root-token`)

- **Secrets** → Enable KV v2, Database, PKI, Transit
- **Access** → Policies, AppRoles, Users
- **Audit** → Enable file/syslog audit
- **Tools** → Token lookup, seal/unseal (dev mode não precisa)

> Em produção: **não use UI para criar segredos** — use Terraform, CLI, CI/CD.

## Roadmap no Projeto

| Semana | O que implementa |
|--------|------------------|
| **4 (Fase 2)** | KV v2 (connection strings, API keys), AppRole auth |
| **4 (Fase 2)** | Database Engine (credenciais Postgres dinâmicas, rotação) |
| **7+ (Fase 4)** | RabbitMQ credentials via Database Engine |
| **7+ (Fase 4)** | mTLS certs via PKI Engine |
| **10+ (Fase 6)** | Transit para criptografar dados sensíveis (PII) |

## Links de Estudo
- [Vault Concepts](https://developer.hashicorp.com/vault/docs/concepts) — 30 min
- [KV v2 Engine](https://developer.hashicorp.com/vault/docs/secrets/kv/kv-v2) — 20 min
- [Database Engine](https://developer.hashicorp.com/vault/docs/secrets/databases) — 30 min
- [AppRole Auth](https://developer.hashicorp.com/vault/docs/auth/approle) — 20 min
- [Policies](https://developer.hashicorp.com/vault/docs/concepts/policies) — 20 min