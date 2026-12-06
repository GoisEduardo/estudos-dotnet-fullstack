# Debugging: Keycloak Bootstrap Admin Não Funcionava

## O Problema
- Keycloak subia (health check UP)
- Realm `estudos` importava corretamente
- Mas **admin `admin`/`admin123` não existia** no realm `master`
- Login no Admin Console falhava: `Invalid username or password`
- API `/realms/master/protocol/openid-connect/token` retornava `invalid_grant` / `user_not_found`

---

## Processo de Debug (Passo a Passo)

### 1. Verificar Logs do Keycloak
```bash
docker compose logs keycloak | findstr /i "bootstrap admin master"
```

**Saída relevante:**
```
KC-SERVICES0050: Initializing master realm
...
type="LOGIN_ERROR", realmId="...", clientId="admin-cli", userId="null", error="user_not_found", username="admin"
```

**Observação:** Log mostrava "Initializing master realm" mas **não havia menção a "Creating initial admin user"** (que aparece quando bootstrap funciona).

---

### 2. Testar se Admin Existia via API
```bash
# Teste direto no token endpoint do master realm
curl -X POST http://localhost:8080/realms/master/protocol/openid-connect/token \
  -d "grant_type=password&client_id=admin-cli&username=admin&password=admin123"
```

**Resultado:** `{"error":"invalid_grant","error_description":"Invalid user credentials"}`

**Confirmação:** Usuário `admin` **não existia** no banco.

---

### 3. Tentar Criar Admin via kcadm.sh (CLI Oficial)
```bash
docker exec estudos-keycloak /opt/keycloak/bin/kcadm.sh config credentials \
  --server http://localhost:8080 --realm master --user admin --password admin123
```

**Resultado:** `Invalid user credentials [invalid_grant]`

**Confirmação:** Nem a CLI conseguia logar — admin **não existia**.

---

### 4. Acessar Página Inicial do Keycloak (Dica Visual)
```bash
curl http://localhost:8080/
```

**Resposta HTML continha:**
```html
<h1>Local access required</h1>
<p>You will need local access to create the administrative user.</p>
<p>To create the administrative user open <a href="http://localhost:8080/">http://localhost:8080/</a>, 
   or set the environment variables <code>KEYCLOAK_ADMIN</code> and <code>KEYCLOAK_ADMIN_PASSWORD</code> 
   when starting the server.</p>
```

**PISTA CRUCIAL:** A própria página de boas-vindas do Keycloak 24.x **diz explicitamente** quais variáveis usar:
- `KEYCLOAK_ADMIN`
- `KEYCLOAK_ADMIN_PASSWORD`

---

### 5. Verificar Variáveis no docker-compose.yml
```yaml
environment:
  KC_BOOTSTRAP_ADMIN_USER: admin          # ← ERRADO para v24+
  KC_BOOTSTRAP_ADMIN_PASSWORD: admin123   # ← ERRADO para v24+
```

**Comparação com Documentação Oficial (Keycloak 24.x):**
| Versão | Variáveis Corretas |
|--------|-------------------|
| ≤ 22.x | `KC_BOOTSTRAP_ADMIN_USER` / `KC_BOOTSTRAP_ADMIN_PASSWORD` |
| **23+** | **`KEYCLOAK_ADMIN`** / **`KEYCLOAK_ADMIN_PASSWORD`** |

---

### 6. Correção e Teste
```yaml
# docker-compose.yml - CORRIGIDO
environment:
  KEYCLOAK_ADMIN: admin
  KEYCLOAK_ADMIN_PASSWORD: admin123
```

```bash
docker compose down -v
docker compose up -d postgres-app keycloak
# Aguarda ~60s
```

**Teste pós-correção:**
```bash
curl -X POST http://localhost:8080/realms/master/protocol/openid-connect/token \
  -d "grant_type=password&client_id=admin-cli&username=admin&password=admin123"
```

**Resultado:** ✅ Token JWT retornado com sucesso!

---

### 7. Reativar Import do Realm
Descomentei a linha do import e subi tudo junto:
```yaml
volumes:
  - keycloak-data:/opt/keycloak/data
  - ./keycloak/realms:/opt/keycloak/data/import:ro
```

```bash
docker compose down -v
docker compose up -d
```

**Resultado final:** Todos os 5 serviços healthy, admin funcionando, realm `estudos` importado.

---

## Lições Aprendidas

| Lição | Aplicação Futura |
|-------|------------------|
| **Leia a página de boas-vindas** | Muitos projetos mostram dicas diretas na UI inicial |
| **Logs não mentem** | "Initializing master realm" ≠ "Creating admin user" — procure a ação específica |
| **Teste via API direta** | Contorna UI e confirma se o recurso existe no backend |
| **CLI oficial é fonte de verdade** | `kcadm.sh` falhando = credenciais inválidas garantido |
| **Versões mudam variáveis de ambiente** | Keycloak 23+ mudou `KC_BOOTSTRAP_*` → `KEYCLOAK_*` — sempre cheque changelog |

---

## Checklist de Debug para Próximas Vezes

- [ ] Health check UP ≠ aplicação funcional
- [ ] Verifique logs por **ação específica** (ex: "Creating admin user")
- [ ] Teste endpoint REST direto (curl/Invoke-WebRequest)
- [ ] Use CLI oficial se disponível (`kcadm.sh`, `vault`, `redis-cli`)
- [ ] Acesse `/` ou `/health` — às vezes a UI dá a dica
- [ ] Confira **versão exata** da imagem vs documentação oficial
- [ ] `docker compose down -v` garante estado limpo para testar bootstrap

---

## Referências

- [Keycloak 24.0 Release Notes](https://www.keycloak.org/2024/04/keycloak-2400-released) — menciona mudança nas env vars
- [Keycloak Server Installation](https://www.keycloak.org/docs/latest/server_installation/#_create_the_initial_admin_user) — docs oficial
- [Keycloak Docker Image](https://quay.io/repository/keycloak/keycloak?tab=tags) — tags e changelog