# Keycloak — Identity Provider & OpenID Connect

## O que é
Keycloak = **Identity Provider (IdP)** open source que implementa **OpenID Connect (OIDC)** e **SAML 2.0**.
Gerencia: usuários, roles, clients, tokens, flows de autenticação, federação (LDAP, social), MFA.

## Conceitos Fundamentais

### Realm
Espaço isolado (tenant). Nosso: `estudos`.
- Tem seus próprios users, clients, roles, flows
- Endpoint base: `http://localhost:8080/realms/estudos`

### Clients (Applications)
Apps que confiam no Keycloak para autenticar.

| Client | Tipo | Flow | Uso |
|--------|------|------|-----|
| `api` | Confidential | Client Credentials + Auth Code | Backend .NET valida tokens, service-to-service |
| `frontend` | Confidential + PKCE | Authorization Code + PKCE | SPA Vue 3 (sem secret no browser) |

### Roles
- **Realm roles**: Globais (`admin`, `user`, `tutor`) → vêm no token em `realm_access.roles`
- **Client roles**: Específicas do client → `resource_access.<client>.roles`

### Tokens OIDC

| Token | Tempo | Uso | Onde |
|-------|-------|-----|------|
| **Access Token** | 15 min (config) | Autorização na API | Header `Authorization: Bearer <jwt>` |
| **Refresh Token** | Dias | Renovar access token | HttpOnly cookie / secure storage |
| **ID Token** | 15 min | Info do user (sub, name, email) | Frontend mostra perfil |

## Flows (Grants) que Usaremos

### 1. Authorization Code + PKCE (Frontend → API)
```
User clica "Login" no Frontend
    │
    ▼
Frontend redirect para: /realms/estudos/protocol/openid-connect/auth
    ?client_id=frontend
    &response_type=code
    &code_challenge=<S256>
    &code_challenge_method=S256
    &redirect_uri=http://localhost:5173/callback
    &scope=openid profile email
    │
    ▼
Keycloak mostra login → User entra com user/pass
    │
    ▼
Keycloak redirect de volta: http://localhost:5173/callback?code=<auth_code>
    │
    ▼
Frontend troca code por tokens (POST /token)
    code=<auth_code>
    &grant_type=authorization_code
    &code_verifier=<original>
    &client_id=frontend
    &client_secret=<secret>
    │
    ▼
Recebe: access_token, refresh_token, id_token
```

### 2. Client Credentials (Service → Service)
```
Backend A quer chamar Backend B
    │
    ▼
POST /realms/estudos/protocol/openid-connect/token
    grant_type=client_credentials
    &client_id=api
    &client_secret=api-secret...
    │
    ▼
Recebe: access_token (sem user, só client roles)
```

### 3. Resource Owner Password (Testes / CLI)
```
POST /token
    grant_type=password
    &username=joao
    &password=senha123
    &client_id=api
    &client_secret=...
```
⚠️ **Não usar em produção** — expõe credenciais do usuário.

## Endpoints Importantes

| Endpoint | Descrição |
|----------|-----------|
| `/.well-known/openid-configuration` | Discovery document (todos endpoints) |
| `/protocol/openid-connect/auth` | Authorization endpoint (login) |
| `/protocol/openid-connect/token` | Token endpoint (troca code/refresh/client_creds) |
| `/protocol/openid-connect/certs` | JWKS (chaves públicas para validar JWT) |
| `/protocol/openid-connect/userinfo` | Info do usuário (precisa access_token) |
| `/protocol/openid-connect/logout` | Logout (revoga refresh token) |
| `/protocol/openid-connect/revoke` | Revoga token específico |

## Como Validar JWT na API (.NET)

```csharp
// Program.cs
builder.Services.AddAuthentication("Bearer")
    .AddJwtBearer("Bearer", options =>
    {
        options.Authority = "http://localhost:8080/realms/estudos";  // Issuer
        options.Audience = "api";                                     // Client ID (aud)
        options.RequireHttpsMetadata = false;                         // Dev only
    });

// Policy baseada em realm role
builder.Services.AddAuthorization(options =>
{
    options.AddPolicy("RequireAdmin", p => p.RequireRealmRole("admin"));
    options.AddPolicy("RequireUser", p => p.RequireRealmRole("user"));
});

// Uso no endpoint
app.MapGet("/admin-only", [Authorize(Policy = "RequireAdmin")] () => "Admin only");
```

## Nosso Realm (`infra/keycloak/realms/estudos-realm.json`)

```json
{
  "realm": "estudos",
  "clients": [
    {
      "clientId": "api",
      "secret": "api-secret-change-in-production",
      "serviceAccountsEnabled": true,
      "standardFlowEnabled": true,
      "defaultClientScopes": ["profile", "email", "roles"]
    },
    {
      "clientId": "frontend",
      "secret": "frontend-secret-change-in-production",
      "attributes": { "pkce.code.challenge.method": "S256" },
      "redirectUris": ["http://localhost:5173/*"]
    }
  ],
  "roles": {
    "realm": [
      { "name": "admin" },
      { "name": "user" },
      { "name": "tutor" }
    ]
  }
}
```

## Admin Console — Acesso e Teste

```
URL: http://localhost:8080/admin
User: admin
Pass: admin123          ← NÃO É "123"
```

### Teste Rápido de Login (via curl)

```bash
# 1. Pegar token com Resource Owner Password (só para teste)
curl -X POST http://localhost:8080/realms/estudos/protocol/openid-connect/token \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "grant_type=password" \
  -d "client_id=api" \
  -d "client_secret=api-secret-change-in-production" \
  -d "username=seu-usuario" \
  -d "password=sua-senha"

# Resposta:
# {
#   "access_token": "eyJ...",
#   "refresh_token": "eyJ...",
#   "id_token": "eyJ...",
#   "expires_in": 900,
#   "token_type": "Bearer"
# }

# 2. Decodificar JWT (header.payload.signature)
# Use: https://jwt.io/ ou `dotnet tool install -g jwt-cli`

# 3. Testar na API
curl -H "Authorization: Bearer <access_token>" http://localhost:5000/auth/me
```

## Admin Bootstrap (Keycloak 24.x)

> **Variáveis corretas:**
> ```yaml
> KEYCLOAK_ADMIN: admin
> KEYCLOAK_ADMIN_PASSWORD: admin123
> ```
> **NÃO use** `KC_BOOTSTRAP_ADMIN_USER` / `KC_BOOTSTRAP_ADMIN_PASSWORD` — não funcionam no Keycloak 24.x.

## Criar Usuário de Teste (via Admin Console)

1. Acesse `http://localhost:8080/admin` → Realm `estudos`
2. **Users** → **Create new user**
   - Username: `teste`
   - Email: `teste@exemplo.com`
   - Email verified: ON
3. **Credentials** → **Set password**
   - Password: `Teste@123`
   - Temporary: OFF
4. **Role Mappings** → **Realm roles** → Assign `user` (e `admin` se quiser)

## Troubleshooting Comum

| Erro | Causa | Solução |
|------|-------|---------|
| `invalid_client` | Client secret errado | Confira `client_secret` no realm JSON |
| `invalid_grant` | User/pass errado ou user não existe | Crie user no Admin Console |
| `redirect_uri_mismatch` | URI não cadastrada no client | Adicione em `redirectUris` no JSON |
| `unauthorized` na API | Token expirado / audience errado | Verifique `Authority` e `Audience` no .NET |
| `PKCE required` | Frontend não mandou code_challenge | Habilite `pkce.code.challenge.method=S256` |

## Links de Estudo
- [Keycloak Concepts](https://www.keycloak.org/docs/latest/getting_started/#concepts) — 30 min
- [OIDC Flows](https://www.keycloak.org/docs/latest/securing_apps/#_oidc_flows) — 45 min
- [Server Admin Guide](https://www.keycloak.org/docs/latest/server_admin/) — referência