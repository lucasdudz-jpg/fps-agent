# Fase 3 — Benchmarks e validação

## Como medir (método validado no PC de referência)
- Cenário: **benchmark embutido do Siege** (Opções → Gráficos → Executar benchmark). Rota sempre igual; ~3,5 s de carregamento +
  ~71 s renderizando. Não é partida real (sem rede/jogadores), mas é o melhor para comparar configurações.
- Série: **1 aquecimento descartado + 2 rodadas** por configuração. Sem aquecimento (`-NoWarmup`) só se o jogo acabou de rodar o
  benchmark. Com driver novo ou cache de shaders recém-ligado, **sempre** com aquecimento (ele recompila shaders).
- Mesmas condições antes e depois: mesmo modo de tela, mesmos gráficos, limites de FPS desligados, programas pesados fechados,
  notebook na tomada, PC ligado há alguns minutos.
- Comando (o jogo pode estar aberto; a série espera ele abrir):
  `bench -Config <antes|depois|nome> -Runs 2` — **rode em segundo plano** (leva ~5 min; a ferramenta tem limite de tempo).
  Bipes: 1 bipe = clicar em **Executar benchmark**; 3 bipes = fim. Use o modelo de mensagem de `comunicacao.md`.
- A análise alinha sozinha no início real do benchmark (pico de carregamento) e usa sempre o mesmo trecho de 45 s; o FPS médio
  que o próprio jogo grava (`jogo-benchmark.ini`) serve de conferência.
- Saída: `PASTAS: <dir1> | <dir2>` (as rodadas válidas) e, por rodada, FPS médio, 1% low, 0,1% low, P99, travadinhas, GPU ocupada.

## Comparar
`compare -A <pastas antes> -B <pastas depois> -NameA Antes -NameB Depois -Out comparacao-<nome>`
- Diferença **real** só com p < 0,05 (Welch) **e** |Δ| maior que o ruído do "antes". Senão: "igual, dentro da variação" — diga
  assim, sem arredondar para ganho.
- Avalie FPS médio, 1% low, 0,1% low, P99, travadinhas, GPU ocupada e temperatura/limitadores (GPU NVIDIA). Latência total
  clique→tela **não** é medível sem hardware dedicado; o PC Latency do Reflex não aparece para o PresentMon no Siege.
- O 0,1% low varia muito com 2 rodadas: só conclua sobre ele se a estatística confirmar.

## Decidir
- Melhorou ou igual sem efeito colateral → manter.
- Piorou de forma real → propor `undo` da mudança suspeita e medir de novo.
- Mudou muita coisa junto → não atribua o ganho a um item específico.

## Armadilhas já vistas (não repita)
- Clique no benchmark fora da janela de gravação gerou "pioras" falsas → por isso a análise alinha e a série grava desde o bipe.
- Limite de FPS ligado esconde diferenças → CAP-01 avisa.
- `MsCPUBusy` com Reflex ligado inclui a espera do Reflex: **não** use como "quanto a CPU aguenta". O teto real da CPU só com um
  teste de diagnóstico (escala de renderização baixa só para medir, depois voltar).
- Jogo minimizado ou coberto não gera quadros → captura sem dados (erro claro, nada é relatado).

## Teste de teto da CPU (opcional, para recomendar upgrade de GPU)
Só se o usuário quiser saber "uma placa de vídeo melhor ajudaria?". Com aprovação: escala de renderização mínima no jogo (pelo menu),
1 aquecimento + 2 rodadas `-Config teto-cpu`, e **voltar a escala** em seguida (confira no `.ini`). FPS médio nesse teste ≈ teto do
processador neste benchmark. Se o teto for bem maior que o FPS atual e a GPU estiver ≥ 95% ocupada, uma GPU mais forte ajuda.
