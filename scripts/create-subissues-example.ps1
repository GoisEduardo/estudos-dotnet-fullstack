<#
.EXEMPLO DE USO PARA SEMANA 2 (Fase 1: Autenticação)
#>

# 1. Defina as sub-issues da semana
$semana2 = @(
    @{
        Title = "[Semana 2.1] Keycloak: Realm, Client, Roles, User Federation"
        Body  = @"
## Objetivo
Configurar Keycloak realm `estudos` com client `api`, roles e user federation.

## Entregáveis
- Realm `estudos` criado via import JSON
- Client `api` (confidential, service accounts enabled)
- Roles: `admin`, `user`, `tutor`
- User federation LDAP/DB (opcional)
- Theme customizado (logo, cores)

## Critério de Aceite
- Login no admin console funciona
- Token JWT emitido com `realm_access.roles`
- `.well-known/openid-configuration` acessível

## Parent Issue
#2
"@
        Labels = @("fase:1", "tipo:auth", "semana:2")
    }
    @{
        Title = "[Semana 2.2] API: JWT Validation + Policies + Token Cache"
        Body  = @"
## Objetivo
Validar tokens JWT do Keycloak na API com policies baseadas em roles.

## Entregáveis
- `AddAuthentication().AddJwtBearer()` configurado com Authority do Keycloak
- Policies: `RequireAdmin`, `RequireUser`, `RequireTutor`
- Token cache em memória (distributed cache depois)
- Endpoint `GET /auth/me` retorna claims do usuário

## Critério de Aceite
- Request com token válido → 200 + claims
- Token expirado → 401
- Role `admin` acessa endpoint `[Authorize(Policy="RequireAdmin")]`
- Cache evita validação repetida (logs mostram 1 validação / N requests)

## Parent Issue
#2
"@
        Labels = @("fase:1", "tipo:auth", "semana:2")
    }
    @{
        Title = "[Semana 2.3] Testes: Contract + Integração Auth"
        Body  = @"
## Objetivo
Testes automatizados para fluxo de autenticação.

## Entregáveis
- Testes de contrato (Pact) para `/auth/me`
- Testes de integração: login → token → acesso protegido
- Testes de policy: admin/user/tutor access matrix
- Coverage ≥ 80% no módulo auth

## Critério de Aceite
- `dotnet test` passa
- Pact broker publica contratos
- Matrix de acesso validada

## Parent Issue
#2
"@
        Labels = @("fase:1", "tipo:test", "semana:2")
    }
    @{
        Title = "[Semana 3.1] Refresh Token Rotation + Revogação"
        Body  = @"
## Objetivo
Implementar refresh token rotation e revogação segura.

## Entregáveis
- Refresh token armazenado em DB (hash + metadata)
- Rotation: novo refresh token a cada uso, antigo invalidado
- Revogação: logout invalida refresh token family
- Endpoint `POST /auth/refresh`, `POST /auth/revoke`

## Critério de Aceite
- Refresh token usado 1x → novo emitido, antigo bloqueado
- Revogação propaga para todos tokens da family
- Tentativa de replay → 401 + alerta de segurança

## Parent Issue
#2
"@
        Labels = @("fase:1", "tipo:auth", "semana:3")
    }
    @{
        Title = "[Semana 3.2] Device Authorization Flow (Opcional)"
        Body  = @"
## Objetivo
Suporte a Device Auth Flow para CLI/TV apps.

## Entregáveis
- Endpoint `POST /auth/device` retorna `device_code`, `user_code`, `verification_uri`
- Polling `POST /auth/token` com `grant_type=urn:ietf:params:oauth:grant-type:device_code`
- UI de verificação `GET /device` (página simples)

## Critério de Aceite
- Fluxo completo device → user approval → token
- Expiração e polling interval respeitados

## Parent Issue
#2
"@
        Labels = @("fase:1", "tipo:auth", "semana:3")
    }
)

# 2. Execute o script
# .\create-subissues.ps1 -ParentIssue 2 -SubIssues $semana2