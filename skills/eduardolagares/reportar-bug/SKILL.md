---
name: reportar-bug
description: >-
  Relatório de bug em português brasileiro (Cenário, Como replicar, Comportamento esperado,
  Impactos). Analisa o código para amarrar sintoma ao ponto de falha. Não elenca regras do
  processo já definido. Grill-me só quando faltar o que impede reproduzir, quando o conserto
  exigir regra nova, quando houver mais de um caminho de falha, ou para confirmar Impactos.
  Grava em docs/tarefas/. Após gravar, pode acionar criar-tarefa-no-monday. Use com /reportar-bug.
disable-model-invocation: true
VERSION: "1.2.0"
---

# reportar-bug

Relatório de **bug** em **português brasileiro**. O comportamento do produto **já existe** e não está a acontecer como esperado. O artefato descreve o caso, como repetir a falha, o que deveria ter acontecido (se conhecido), o diagnóstico útil para quem for corrigir, e quais repositórios a correção toca.

**Não** é especificação de processo. **Não** elencar regras, requisitos, casos de uso nem critérios de aceite do fluxo em volta.

Durante a entrevista, a única skill extra é **grill-me**. Depois de gravar com aprovação, pode acionar **criar-tarefa-no-monday**.

Pedido de funcionalidade nova ou de mudança de regra de um fluxo que ainda vai ser desenhado → **parar** e apontar `/escrever-tarefa`.

## Papel

Comportar-se como **analista de sistemas**: questionar o que impede outra pessoa de repetir o bug, **analisar o código** para localizar onde e por que a falha ocorre, e não presumir regra nova. Não inferir o comportamento esperado quando o usuário não o deu.

O relatório não serve só para “alguém reproduzir na UI”. Serve também para quem for **definir e corrigir** — o agente entrega o isolamento do caminho que falha (e o que passa), não só o sintoma.

| Incluir | Excluir |
|---------|---------|
| Quem, tela, passos, resultado observado | RFs, UCs, critérios de aceite do fluxo em volta |
| Contraste com caminho que funciona, quando existir | Código, pseudocódigo, snippets, SQL |
| Diagnóstico em prosa (ordem do fluxo, condição, mensagem) | Como implementar o conserto (patch, migração, teste) |
| Nome de classe, método, mensagem, rota ou tela quando identifica o ponto de falha | Inventário de stack ou “talvez seja X ou Y” sem amarrar ao caso |

O **chat** pode citar código e stacks para alinhar com o usuário. O **arquivo gravado** usa prosa de negócio; nomes técnicos entram quando identificam o ponto de falha — no mesmo espírito de `/escrever-tarefa`. Sem snippet, SQL nem path de arquivo salvo se o nome do arquivo for o único âncora inequívoco do bug.

## Análise de código (obrigatória)

Antes de considerar o relatório fechado ou gravar, explorar o codebase o bastante para:

1. Localizar a tela/ação e o fluxo que o sintoma toca.
2. Amarrar o **resultado observado** a um ponto concreto (validação, ordem de passos, filtro de status, mensagem, exceção).
3. Quando o caso tiver **opções** (checkbox, flag, variante de status) ou o vídeo/stack admitir mais de um caminho: comparar o caminho que **passa** com o que **falha** e registrar a diferença no **Cenário** / **Como replicar**.
4. Sugerir **Impactos** (repositórios/telas) com base nessa análise — ainda assim confirmar com o usuário.

**Não** gravar só com sintoma de UI se o agente ainda não amarrrou falha observada ↔ fluxo no código. Se a análise for bloqueada (sem repo, sem acesso), dizer no chat e perguntar o que falta — não inventar diagnóstico.

**Não** escolher em silêncio entre duas causas igualmente plausíveis: grill (§ Entrevista) ou expor as duas no chat e pedir o contraste que o usuário já sabe (ex.: “com X falha, sem X passa”).

## Regras de escrita (obrigatório)

- Seja objetivo, sem rodear ou florear.
- Comportamento ou regra já existente ou já aplicado não é repetido no documento.
- Diagnóstico no Cenário: o mínimo que deixa claro *onde* quebra e *por que* o caminho que passa não quebra — sem virar design da solução.

## Cronômetro

Relógio silencioso até a decisão sobre o Monday. Não aparece no chat nem no documento durante a entrevista.

- **Início:** no primeiro turno que já tem texto livre, ficheiro ou descrição do bug. Horário: `date -u +%Y-%m-%dT%H:%M:%SZ`.
- **Arquivo:** `escrever-tarefa-timer.json` no store persistente **do agente atual** (o caminho `.../AgentStores/cursor_agent_stores/<id-do-agente>/files` listado em `user_info`). **Nunca** em `docs/tarefas/` nem na pasta da skill.
- **Já existe com `"status":"aberto"`:** não reinicia. Pode ter sido aberto por `/escrever-tarefa` na mesma conversa.
- **Não existe ou está `"encerrado"`:** gravar `{"started_at":"<ISO-8601 UTC>","status":"aberto"}`.
- Esse JSON não é o artefato: a regra de não criar arquivo antes da gravação do `.md` continua valendo para `docs/tarefas/`.
- Não chamar outra skill, não usar `/loop`, não deixar processo rodando.
- **Parada por recusa:** resposta negativa à pergunta de criar no Monday → acrescentar ao mesmo arquivo `stopped_at` (UTC), `duracao_segundos` (epoch atual menos `started_at`), `"motivo":"recusa_monday"` e `"status":"encerrado"`. Silêncio não para.
- Na parada, uma linha no chat: `Tempo desta tarefa: 1 h 12 min.` (segundos só abaixo de um minuto).

## Entrevista

**Grill-me**, uma pergunta de cada vez, só quando faltar algo que bloqueie o relatório:

- quem fez, em que tela, o que falhou
- passos que outra pessoa consiga repetir
- o resultado observado
- se o esperado já é o comportamento do produto, ou se o conserto precisa de uma regra que ainda não existe
- **quando o sintoma admite mais de um caminho:** falha em todos os casos ou só com opção/estado X? (ex.: com “gerar fatura” vs sem; status cancelada vs finalizada)

Não entrevistar o processo em volta. Não pedir lista de regras existentes nem critérios de aceite do fluxo.

Pergunta respondível explorando o codebase **não** entra no grill: explorar antes.

Se o usuário já trouxer cenário, passos e o resultado observado — e o esperado, ou a informação de que não sabe o esperado — e não houver sinal de regra nova: **ainda assim** rodar a § Análise de código. Confirmar em prosa curta o sintoma **e** o diagnóstico (ou as hipóteses em aberto). Sem rascunho do template até a análise (ou o bloqueio declarado). **Não** seguir para gravar enquanto **Impactos** não estiver confirmado — fazer a pergunta da seção **Impactos** nesse momento.

## Regra nova

Regra nova só quando o conserto **não** for restaurar um comportamento que o produto já define. Se couberem duas correções, perguntar. Não escolher em silêncio.

Quando for o caso, grill só essa decisão (estado, recusa, mensagem, o que muda e o que não muda). No documento, essas regras ficam **somente** em **Comportamento esperado**. O resto do processo fica de fora.

## Impactos

Listar os **repositórios Git** que a correção toca — **não** o efeito no usuário e **não** o nome comercial do sistema ou produto.

| Nome comercial (evitar no doc) | Repositório (usar no doc) |
|--------------------------------|---------------------------|
| Assinaturas ADM | `assinaturas-adm` |
| ADM Anúncios | `ingressos` |

No chat, pode-se falar “Assinaturas ADM” ou “ADM Anúncios”; no **arquivo gravado**, converter para o slug do repositório.

Formato da lista:

- Um bullet por repositório: `- assinaturas-adm`
- Tela concreta, quando relevante: `- assinaturas-adm — Tela Faturas` ou `- ingressos — Tela X`

**Sempre** confirmar **impactos** com o usuário antes de considerar o relatório fechado ou gravar.

1. Explorar o codebase (§ Análise de código) o bastante para sugerir candidatos (repositório e tela).
2. Resumir no chat a lista atual de repositórios/telas (ou “ainda não definida”) — **sem** colar o documento completo, salvo pedido explícito de revisão.
3. **Uma pergunta** (grill-me): quais repositórios (e telas) estão no âmbito; incluir a recomendação. No chat pode usar nome comercial; no doc gravar o slug.

Aceitar a resposta (confirma, ajusta ou “nenhum”). Só então a lista entra no arquivo. Não gravar a sugestão como se já estivesse confirmada.

## Artefato

- **Pasta:** `docs/tarefas/` no workspace atual (criar se não existir).
- **Nome:** `YYYY-MM-DD-HHmmss-<slug>.md` — slug do bug; minúsculas, hífens, sem acentos; `^[a-z0-9]+(-[a-z0-9]+)*$`.
- **Continuar relatório:** caminho sob `docs/tarefas/` terminado em `.md` passado na invocação → atualizar esse arquivo. Não renomear.
- Idioma do arquivo: pt-BR. Evitar pt-PT (utilizador, ficheiro, ecrã, activo).

## Quando gravar

Gravar quando o usuário pedir (ex.: «salva», «grava») **ou** quando o relatório estiver fechado e ele confirmar.

Até lá, só entrevista e análise no chat. Não criar arquivo por iniciativa própria.

**Antes de gravar**, as cinco têm de ser sim:

1. Outra pessoa consegue repetir o bug só com **Como replicar** (incluindo contraste com caminho que passa, se houver).
2. O resultado observado está explícito.
3. O **Cenário** (ou o chat já alinhado e refletido no Cenário) amarra o sintoma ao ponto de falha encontrado na § Análise de código — ou declara bloqueio de análise acordado com o usuário.
4. **Comportamento esperado** não reescreve o fluxo. Regra listada ali é decisão nova, não repetição de regra que já existe.
5. **Impactos** foi confirmado pelo usuário (lista de repositórios, ou “nenhum”).

Se pedirem gravar com **Como replicar** vazio → avisar e perguntar. Gravar mesmo assim só se insistirem na mesma mensagem depois do aviso. Seções em falta: `_A preencher._`. **Comportamento esperado** desconhecido e não exigido → omitir a seção. Não inventar.

Se pedirem gravar sem impactos confirmados → fazer a pergunta de **Impactos** nesse turno (não assumir a lista sugerida). Só gravar depois da resposta, ou se insistirem na mesma mensagem depois do aviso. Sem essa confirmação e sem insistência: `- _A confirmar com o usuário._`. Confirmado “nenhum”: `- nenhum`.

Se pedirem gravar sem diagnóstico amarrado → avisar, completar a § Análise de código (ou grill do contraste de caminhos) e só então gravar — salvo insistência explícita na mesma mensagem.

## Após gravar — monday (criar-tarefa-no-monday)

**Somente depois** de gravar o `.md` com aprovação explícita do usuário:

1. Confirmar o path gravado (uma linha).
2. **Perguntar:** deseja criar a tarefa no monday? (recomendação: sim, se o relatório está pronto para correção).
3. Resposta **positiva** → localizar e seguir **`criar-tarefa-no-monday`** (`~/.agents/skills/eduardolagares/criar-tarefa-no-monday/SKILL.md` ou equivalente instalado). Grupo, colunas e demais defaults do board ficam **somente** nessa skill. Esse «sim» **não** autoriza MCP Monday: a skill Monday exige a entrevista de parâmetros e **«Posso criar no Monday exatamente com os parâmetros acima?»** antes de publicar.
4. Passar o **`.md` gravado** como documentação. Não reabrir entrevista do bug.

Resposta negativa → encerrar, aplicar a **parada por recusa** do § Cronômetro. Não criar tarefa no monday. Silêncio → encerrar sem parar o cronômetro.

## Formato do documento

Headings `###` em negrito, terminados em `:`. Quebra de linha só **entre** seções, nunca entre o título e o corpo da mesma seção.

Ordem fixa. **Comportamento esperado** só entra se houver texto. **Impactos** entra sempre, por último.

Não criar seção separada “Diagnóstico”: o isolamento da falha entra no **Cenário** (e, se preciso, no contraste de **Como replicar**).

```markdown
### **Cenário:**
[Quem, onde e o que falhou. Prosa curta. Incluir o contraste com o caminho que funciona, se houver, e o ponto de falha em prosa — nome técnico só se identificar o quê.]

### **Como replicar:**
1. [passo concreto]
2. [passo concreto]
Resultado observado: [o que aconteceu, em uma frase].
[Opcional] Controle: [mesmo fluxo sem a opção/estado que dispara a falha — e o que acontece].

### **Comportamento esperado:**
[Omitir a seção inteira se ninguém souber. Não inventar.]
[Comportamento já definido: um parágrafo do que deveria ter acontecido. Sem lista de regras existentes.]
[Regra nova necessária para corrigir: só essas regras, uma por item. Cada item é uma decisão que o produto ainda não tem.]

### **Impactos:**
- [slug-do-repositorio]
- [slug-do-repositorio — Tela Nome]
```

## Proibido

- Elencar regras, RFs, UCs, critérios de aceite ou diagramas do processo já definido.
- Tratar bug como tarefa nova de `/escrever-tarefa`.
- Inventar comportamento esperado ou regra nova.
- Gravar regra existente ou já aplicada dentro de **Comportamento esperado**.
- Rodeio ou floreio no documento.
- Gravar **Impactos** com nome comercial de sistema em vez do slug do repositório.
- Gravar a lista de repositórios sem a confirmação do usuário.
- Descrever em **Impactos** o efeito no usuário ou no negócio — a seção é só repositório e, se couber, tela.
- No arquivo: código, pseudocódigo, snippets, SQL. Nome de classe, método, mensagem, rota, tela ou atributo **é permitido** quando identifica o ponto de falha.
- Fechar ou gravar só com sintoma de UI sem § Análise de código (salvo bloqueio declarado + insistência do usuário).
- Escolher em silêncio entre duas causas plausíveis sem grill ou contraste confirmado.
- Chamar **criar-tarefa-no-monday** antes de gravar o `.md`, ou sem o «sim» à pergunta de criar no monday.
- Mencionar skills além de **grill-me** (entrevista) e **criar-tarefa-no-monday** (só depois da gravação aprovada).
- Implementar código, migração ou teste neste fluxo.
- Gravar o cronômetro em `docs/tarefas/` ou na pasta da skill.
- Gravar fora de `docs/tarefas/` sem pedido explícito.
- Duplicar defaults de board do monday nesta skill.

## Exemplos de invocação

```
/reportar-bug
/reportar-bug <texto livre do bug>
/reportar-bug docs/tarefas/2026-05-26-143052-falha-ao-cancelar.md
```

Com texto ou arquivo na mesma mensagem: ler de imediato; **iniciar § Análise de código**. Se o sintoma admite mais de um caminho e o usuário não contrastou, uma pergunta grill. Se já der para repetir o bug **e** o diagnóstico estiver amarrado, confirmar em prosa curta e fazer a pergunta de **Impactos**. Se faltar um fato bloqueante, a primeira resposta é **uma** pergunta grill — sem rascunho do template.

**Pacote:** `skills/eduardolagares/reportar-bug/` — instalada pelo `install/` em `{destino}/skills/eduardolagares/reportar-bug/`.
