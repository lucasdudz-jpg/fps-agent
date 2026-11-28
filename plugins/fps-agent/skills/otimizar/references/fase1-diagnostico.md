# Fase 1 — Diagnóstico completo + benchmark inicial

## 1. Diagnóstico (jogo fechado)
- `guard` → se bloqueado, peça para fechar o Siege (e o Ubisoft Connect, se possível).
- `diagnose` → gera `inventory-*.json` (dados brutos) e `diagnostico-*.json/.md` (achados). Leia o JSON: cada achado traz
  `severidade`, `titulo`, `porque`, `o_que_fazer`, `quem_faz`, `evidencia`, `confianca`, `dados`, `mudancas` (prontas para o
  plano), `manual`, `reverter`, `validar`. `erros_regras` não vazio = diagnóstico parcial: diga isso.
- Seções `nao_verificado` têm motivo (ex.: "requer administrador"). Não invente o valor: diga "não verificado".
- O teste de boost (3 s de carga no processador) roda sozinho com o jogo fechado.

## 2. Complete o que as regras não leem
Pergunte de forma direta (até 3 perguntas):
- Placa NVIDIA: "Você usa limite de FPS no NVIDIA App? Qual?" e confira Shader Cache / RTX Dynamic Vibrance (GPU-05) — pela tela se
  houver controle de tela, senão com o manual `manuais/nvidia.md`.
- Programas de RGB/periféricos (BG-01): "Você usa o <programa> para alguma coisa (luzes, macros do mouse, ventoinhas)?" Só os que
  ele **não usa** entram no plano.
- O que incomoda no jogo (FPS baixo? travadinhas? atraso?). Isso orienta a prioridade.

## 3. Benchmark inicial
Siga a seção "Como medir" de `fase3-validacao.md` com `-Config antes`. Antes:
- Limites de FPS desligados **só durante a medição** (jogo e painel). Anote os valores para devolver depois (registre com `note`).
- Depois: `diagnose -Bench "<pasta da 1ª rodada>\summary.json"` para o achado de gargalo (LIM-01) e de limite ativo (CAP-01).

## 4. Entrega do diagnóstico (formato)
1. **Seu PC em 1 linha** (CPU · GPU · memória · monitor).
2. **Medição de agora**: FPS médio, 1% low, travadinhas, quem limita (GPU ou CPU), em linguagem simples.
3. **O que encontrei**, por relevância: 🔴 / 🟠 / 🟡, cada um com 1 frase de porquê e quem faz.
4. **Plano em lotes**: (a) o agente faz agora, (b) você faz com manual (BIOS/painel), (c) físico/upgrade. Para cada lote:
   benefício esperado + nível de evidência + risco + como desfazer. Sem promessa de número.
5. "Posso começar pelo lote (a)?"

Se nada relevante aparecer: diga que o PC já está bem configurado e pule para o relatório (com o benchmark como prova).
