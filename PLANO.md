# Mentor de Estudos: plano de 12 semanas

Projeto pessoal de estudo de back end .NET 10. Ritmo: 1 hora por dia.
Espelha três serviços reais: progresso-estudante (leitura e cache), copilot-chat (RAG) e prova-correcao (fila e correção com IA).

## Decisões em aberto
- [ ] LLM: decidir até a semana 6. Até lá, usar implementação falsa atrás de `IChatClient` (`Microsoft.Extensions.AI`).
- [x] Fila: RabbitMQ primeiro (sem. 7-8), SQS via LocalStack depois (sem. 9), atrás da interface `IFilaMensagens`.
- [x] .NET 10.

## Sessão de 1 hora
| Min | Atividade |
|---|---|
| 0-5 | Escrever de memória o que lembra da sessão anterior |
| 5-45 | Construir: teste vermelho, código, verde |
| 45-55 | Anotar 3 linhas: o que fiz, o que errei, o que aprendi |
| 55-60 | Deixar o próximo passo escrito (teste vermelho já criado) |

Dia ruim (20-30 min): ler uma classe do trabalho e explicar em voz alta, escrever um teste para código existente ou revisar anotações.

## Semanas

### Semana 1: Fase 0, base
- [ ] `docker compose -f infra/docker-compose.yml up -d` sobe Postgres, Redis, Keycloak e OpenBao
- [ ] `GET /health` na Api
- [ ] Serilog com saída JSON e correlation id
- [ ] ArchitectureTests (NetArchTest ou ArchUnitNET) protegendo as camadas
- [ ] Primeiro ADR: estrutura de camadas

### Semanas 2-3: Fase 1, autenticação
- [ ] Realm e clients no Keycloak (usuário aluno e client de serviço)
- [ ] API valida JWT (OIDC) e expõe policies por papel
- [ ] Fluxo `client_credentials` com cache do token e `SemaphoreSlim`
- [ ] Teste: aluno A recebe 403 ao pedir dados do aluno B
- [ ] ADR: autorização por recurso

### Semana 4: Fase 2, segredos
- [ ] Segredos lidos do OpenBao (KV v2) como provider de configuração
- [ ] AppRole em vez de token fixo
- [ ] Senha dinâmica do Postgres (database secrets engine)
- [ ] ADR: onde ficam segredos e por quê

### Semanas 5-6: Fase 3, Progresso
- [ ] Minimal API de leitura (cursos, indicadores) com `ApiResponse` e `ProblemDetails` sem vazar exceção
- [ ] Cache L1 (memória) + L2 (Redis) com single-flight e chave versionada
- [ ] Redis fora do ar não derruba a requisição (captura de timeout e conexão)
- [ ] Testes de integração com Testcontainers
- [ ] Decisão do LLM tomada ao fim da semana 6

### Semanas 7-8: Fase 4, correção assíncrona
- [ ] `IFilaMensagens` + adaptador RabbitMQ
- [ ] `POST /correcoes` grava a questão e publica na fila
- [ ] Worker grava o resultado antes do webhook; deleta a mensagem só no fim; idempotente
- [ ] DLQ com retentativas limitadas
- [ ] Saída do LLM em JSON schema
- [ ] Webhook com assinatura HMAC e allowlist de destino; log sem corpo do aluno
- [ ] ADR: idempotência e DLQ

### Semana 9: Fase 5, segundo broker
- [ ] Adaptador SQS (LocalStack) com a mesma regra de negócio
- [ ] Troca por configuração
- [ ] ADR comparando RabbitMQ e SQS (entrega, ordem, DLQ, custo, operação)

### Semanas 10-11: Fase 6, Tutor RAG
- [ ] Ingestão: texto, chunking, embeddings, pgvector
- [ ] Busca híbrida (vetor + `tsvector`)
- [ ] Classificador de pergunta
- [ ] Resposta em streaming SSE
- [ ] Contexto da conversa buscado uma vez por pergunta
- [ ] ADR: estratégia de chunking

### Semana 12: Fase 7, qualidade
- [ ] OpenTelemetry com trace do HTTP até o LLM
- [ ] Conjunto dourado de perguntas com NDCG e MRR
- [ ] Teste de carga com k6
- [ ] ADR final: o que aprendi e o que faria diferente

## Revisão de domingo (15 min)
Releia as anotações da semana e escolha as 3 coisas da próxima.

## Comparar com o trabalho (1 vez por semana)
| Tema | Onde ver no serviço real |
|---|---|
| Token com cache | `servico-progresso-estudante` → `TokenAdapter` |
| Cache dois níveis | `servico-progresso-estudante` → `CacheDoisNiveisAdapter` |
| Gateway de LLM | `servico-prova-correcao` → `LiteLlmGateway` |
| Worker de fila | `servico-prova-correcao` → `RealizarCorrecaoConsumer/Worker.cs` |
| RAG e stream | `servico-copilot-chat` → `EnviarPerguntaParaGenAIUsandoStreamUseCase` |
