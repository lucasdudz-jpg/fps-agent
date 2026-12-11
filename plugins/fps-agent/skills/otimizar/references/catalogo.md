# Catálogo de achados — o que significam e como priorizar

O diagnóstico (`tools/analyze/rules.py`) gera os achados. Este arquivo explica cada um para você decidir e explicar ao usuário.
Prioridade = impacto esperado × certeza ÷ (risco + esforço). Comece pelo que é **alto impacto e fácil** (monitor, cabo, plano
de energia, perfil da memória), depois o que é automático, por último BIOS/upgrade.

## Achados (id → leitura)
| Id | Problema | Impacto típico | Evidência | Quem faz |
|---|---|---|---|---|
| MON-01 | Monitor ligado na placa-mãe (vídeo integrado) com placa de vídeo dedicada presente | enorme | consenso | físico |
| MON-02 | Windows abaixo da taxa máxima do monitor (ex.: 60 de 144 Hz) | enorme na fluidez | oficial | manual (Configurações) |
| JOGO-01 | Taxa de atualização do jogo abaixo da do monitor | alto na fluidez | oficial | manual (menu do jogo) |
| NOTE-01 | Notebook na bateria | enorme | oficial | físico |
| NOTE-02 | Siege sem preferência pela GPU dedicada (notebook com 2 GPUs) | enorme | oficial | agente (HKCU) |
| CPU-01 | Boost do processador desligado (preso no clock base). Desktop: BIOS. Notebook na tomada: modo de energia/app do fabricante; na bateria: não avaliado | alto (~10–15% de clock) | **medido** (era o caso no PC de referência) | manual |
| CPU-02 | X3D de 2 CCDs (7900X3D/7950X3D/9900X3D/9950X3D) fora do plano Equilibrado / sem driver de chipset / sem Modo de Jogo | alto | consenso (orientação da AMD a reviewers) | agente + manual |
| RAM-01 | Memória abaixo da velocidade de fábrica (lida do código do pente: G.Skill, Corsair, Kingston, Crucial) = alta; código desconhecido e velocidade padrão (DDR4 ≤ 2666, DDR5 ≤ 4800) = média, "conferir a etiqueta"; notebook = só informativo | alto no Siege | **medido** (a atualização de BIOS desligou o EXPO) | manual (BIOS) |
| RAM-02 | 1 pente = alta (compra). 2+ pentes com rótulo de "mesmo canal" = só conferir o manual (confiança baixa; rótulos variam por fabricante) | alto | consenso | compra / conferir |
| RAM-03 | < 16 GB | médio (travadinhas) | consenso | compra |
| ENE-01 | Plano "Economia de energia" | alto | oficial | agente |
| JOGO-02 | V-Sync ligado. Sem G-SYNC/FreeSync = desligar. Com G-SYNC/FreeSync = escolha do jogador (V-Sync + Reflex é recomendado pela NVIDIA) — **pergunte antes** | atraso de entrada | oficial (NVIDIA) | agente (.ini) |
| JOGO-03 | Reflex desligado (NVIDIA) = ligar. Ligado ("Ativado" ou "+ Boost") = info: o melhor modo varia por PC, **só teste A/B decide** | atraso / incerto | oficial / hipótese | agente (.ini) |
| JOGO-04 | Raw Input desligado | consistência da mira | consenso | agente (.ini) |
| JOGO-05 | Limite de FPS do jogo abaixo do monitor; ou limite atrapalhando a medição | médio | consenso | manual |
| GPU-01 | Driver de vídeo desatualizado | incerto | **medido** (parte do pacote +1,8%) | assistido |
| GPU-02 | Placa de vídeo com menos linhas PCIe que o máximo (x8 de x16) | médio | consenso | físico |
| GPU-03 | Resizable BAR desligado | baixo/incerto no Siege | oficial (NVIDIA: até ~10% em alguns jogos) | manual (BIOS) |
| GPU-04 | Placa reduzindo clock por temperatura (no benchmark) | médio | oficial | físico (limpeza) |
| GPU-05 | (info) Conferir painel NVIDIA (Shader Cache, RTX Dynamic Vibrance, limite) — conferência, não bloqueia o veredito | incerto | **medido** (achado escondido no PC de referência) | assistido |
| CPU-03 | Sem driver de chipset AMD | baixo | **medido** (sem ganho medido) | assistido |
| WIN-01 | Modo de Jogo desligado | baixo | oficial | agente |
| WIN-02 | Gravação em segundo plano ligada | baixo/médio | oficial | agente |
| WIN-03 | Reinício pendente | baixo | oficial | físico |
| DISK-01/02 | Jogo em HD / pouco espaço | médio (carregamento, travadinhas) | consenso | manual |
| BG-01 | Programas de RGB/periféricos sempre ligados | baixo | **medido** (parte do pacote +1,8%) | agente — **só os que o usuário não usa** |
| BG-02 | Overlay de terceiros aberto | anti-cheat/latência | oficial | manual |
| BIOS-01 | BIOS com 18+ meses | incerto em FPS | **medido** (BIOS nova revelou o boost desligado) | manual |
| SEG-01 | Proteção exigida pela ranqueada desligada | acesso à ranqueada | oficial | manual (religar) |
| LIM-01 | Quem limita: GPU (≥ 95% ocupada) ou CPU/memória (≤ 80%) | orienta o resto | **medido** | — |
| CAP-01 | Medição presa num limite de FPS | invalida a medição | **medido** | manual |

"Medido" = medido no PC de referência (1 PC). Em outro hardware o efeito pode ser diferente: **meça**.

## O que as regras não leem (complete conversando ou pela tela)
- Painel da NVIDIA/AMD (limite de FPS, Shader Cache, filtros) — o usuário conta ou você olha pela tela, se tiver controle de tela.
- Opções do jogo cujo número no `.ini` não tem significado confirmado (escala de renderização, texturas, sombras): leia no menu.
- Taxa de sondagem do mouse, overdrive do monitor, temperatura do processador: perguntar ou deixar como "não verificado".

## Mitos e tweaks que **não** fazemos (e por quê)
| Pedido comum | Resposta |
|---|---|
| "Desliga a Integridade de Memória / VBS que dá FPS" | Proibido: tira da ranqueada. Ganho pequeno e o risco não vale. |
| "Plano Ultimate Performance / desligar estacionamento de núcleos" | Sem ganho medido em PCs de mesa modernos; **piora** X3D de 2 CCDs. Só trocamos se estiver em Economia. |
| Desligar HPET, timer resolution, bcdedit, MSI mode, MPO, "otimizações de rede" | Sem evidência sólida em jogos atuais; alguns quebram o sistema. Não fazemos. |
| Debloat / remover apps do Windows / "serviços seguros para desativar" | Risco de quebrar o Windows e atualizações. Só desativamos programas de terceiros que o usuário diz não usar. |
| Prioridade "Alta" no Gerenciador de Tarefas, afinidade | Mexe no processo do jogo: risco com o anti-cheat, ganho não comprovado. Proibido. |
| "Executar como administrador" / desativar otimizações de tela cheia | No Siege X (DX12) o modo de exibição já é o mais rápido (medido: "Independent Flip"). Sem ganho. |
| Reflex "Ativado + Boost" sempre (ou "Ativado" sempre) | Varia por PC. No PC de referência o Boost custou 1,6% de FPS, mas isso é 1 PC: em outro pode ser o contrário. Só com teste A/B. |
| Baixar resolução / escala de renderização | Fora da regra de clareza visual. Só como teste de diagnóstico, voltando depois. |
| Overclock agressivo de GPU/CPU | Fora do escopo da v1 (estabilidade). PBO/Curve Optimizer: só como ideia avançada, com testes de estabilidade, decisão do usuário. |

## Limite de FPS para jogar (pergunta frequente)
- Para **medir**: desligar todos os limites (jogo e painel), senão as medições batem no teto (CAP-01).
- Para **jogar**: com Reflex ligado e V-Sync desligado, um limite um pouco acima da taxa do monitor (ou nenhum) é bom. Limite
  bem acima do monitor (ex.: 400 em 240 Hz) diminui calor/ruído sem efeito perceptível. Se usar G-SYNC/FreeSync com V-Sync,
  o Reflex já limita um pouco abaixo da taxa do monitor. Deixe a escolha ao usuário, com essa explicação.
