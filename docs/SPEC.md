# SPEC — FPS Agent 0.1.0 (produto compartilhável)

Rigor: **L3**. Roda no PC de outras pessoas, altera configurações do sistema e envolve anti-cheat: um erro silencioso custa caro.

## Objetivo
Pacote instalável no Claude Code para que qualquer jogador (sem conhecimento técnico) leve o PC ao máximo que o hardware permite
no Rainbow Six Siege X. Fluxo: diagnóstico → plano aprovado → execução reversível → validação medida → relatório. Não pode
arriscar a conta, a estabilidade nem a clareza visual.

## Escopo
- Plugin `fps-agent` (marketplace no mesmo repositório) com 3 skills: `otimizar`, `medir`, `desfazer`.
- Ferramentas portáteis (`tools/`):
  - inventário somente leitura;
  - motor de regras determinístico;
  - captura (PresentMon/nvidia-smi/WMI);
  - análise estatística;
  - executor de lotes aprovados (1 UAC);
  - desfazer;
  - registro de mudanças manuais;
  - relatório final HTML.
- Manuais-base personalizáveis: BIOS ASUS/MSI/Gigabyte/ASRock/genérico, NVIDIA, AMD/Intel, Windows.
- Hook de segurança (PreToolUse) enquanto uma skill do plugin estiver ativa.
- GPUs: NVIDIA completa; AMD/Intel com diagnóstico e benchmark completos, painéis só com manual básico.

## Fora de escopo
- Outros jogos.
- macOS/Linux.
- Overclock (PBO/Curve Optimizer/GPU OC).
- Automação de BIOS e de painéis de GPU sem a aprovação/clique do usuário.
- Qualquer alteração de segurança (VBS/HVCI, Defender, Secure Boot, TPM).
- Interação com o processo do jogo.
- Serviço residente.
- Telemetria.

## Regras de negócio
| ID | Regra |
|---|---|
| R-01..R-14 | Herdadas da v0, validadas no PC de referência: Guard, aprovação, backup antes, verificação, ordem inversa, elevação, captura sem resíduos, critério estatístico, erro estrutural, lista de bloqueio, conflito de alvo, `.ini` byte a byte, ledger tolerante, captura com frame generation/cobertura. Ver `tools/safety/FpsSafety.psm1` e `tests/`. |
| R-20 | Portabilidade: nenhum caminho, idioma, marca ou dado do PC do autor no código. Jogo descoberto pela Steam/Ubisoft/registro; Documentos real; CPU via WMI (independe do idioma); GPU NVIDIA opcional. |
| R-21 | Dados do usuário em `%LOCALAPPDATA%\FPSAgent` (fora do plugin): atualizar ou desinstalar o plugin não apaga o histórico de reversão. |
| R-22 | Diagnóstico determinístico: o mesmo inventário gera os mesmos achados. Cada achado traz severidade, quem faz, evidência (medido/oficial/consenso/hipótese), mudanças prontas, manual, reversão e validação. |
| R-23 | Mudanças propostas pelas regras usam só os tipos do FpsSafety. Nunca há mudança para alvos de segurança. Seção não verificada nunca gera acusação. |
| R-24 | Lote aprovado: mudanças de usuário (HKCU/.ini) rodam sem elevação; as de máquina vão num único processo elevado (1 UAC), que recebe a pasta de dados explicitamente. |
| R-25 | Veredito "perto do máximo": `indefinido` sem benchmark; `nao` com pendência alta acionável; `quase` com só média; `sim` sem pendência acionável. |
| R-26 | Downloads só de fonte oficial, com hash fixo e assinatura do fornecedor conferidos; sem isso, nada é instalado. |
| R-27 | Hook: bloqueia sempre os comandos que desligam proteções, tocam no anti-cheat ou no processo do jogo, injetores/overlays, `irm`/`iex` e apagar o ledger. Com o jogo aberto, bloqueia também mudanças no sistema. Leitura e medição nunca são bloqueadas. |
| R-28 | Comunicação: primeira linha = ação; passos curtos; nível de evidência explícito; nenhuma promessa de FPS. |

## Critérios de aceite
| ID | Critério | Verificação |
|---|---|---|
| AC-01, AC-02 | Inventário não altera nada; termina em < 60 s; seções obrigatórias; "não verificado" com motivo; boost testado só com o jogo fechado | `tests/Test-DiagReadOnly.ps1` |
| AC-03..AC-07 | Guard, ledger, aplicar/restaurar exato, ordem inversa, handlers | `tests/Test-Safety.ps1` (54 casos; 39 exigem jogo fechado) |
| AC-08, AC-09 | Captura sem resíduos; manifesto completo; GPU não NVIDIA aceita; CPU por WMI | `tests/Test-Capture.ps1` |
| AC-10..AC-13 | Métricas batem com o exemplo calculado à mão; estatística; erro estrutural; HTML autocontido | `tests/test_analyze.py` |
| AC-14, AC-15 | Sem persistência, sem APIs de processo/handle; nenhuma função com nome de apelido; scripts com BOM | `tests/Test-StaticPolicy.ps1` |
| AC-20 | PC de referência (já otimizado) não gera achado alto nem erro de regra | `tests/test_rules.py` |
| AC-21 | Cada problema comum dos PCs simulados (monitor na placa-mãe, 60 Hz, sem XMP/EXPO DDR4/DDR5, 1 pente, 8 GB, boost desligado, X3D de 2 CCDs, Economia de energia, notebook na bateria/GPU errada, GPU AMD, V-Sync/Reflex/Raw Input, segurança desligada, HD/espaço, Game DVR/Modo de Jogo, BIOS antiga, driver novo) é detectado sem falso positivo nos demais | `tests/test_rules.py` |
| AC-22 | Inventário todo "não verificado" ou vazio não derruba o diagnóstico nem gera acusações | `tests/test_rules.py` |
| AC-23 | Toda mudança proposta usa um tipo suportado, tem descrição e nunca toca alvo de segurança | `tests/test_rules.py` |
| AC-24 | Veredito segue a R-25; detecção de limite de FPS (CAP-01) | `tests/test_rules.py` |
| AC-30, AC-31 | Hook bloqueia/libera conforme a R-27, de ponta a ponta (stdin → exit 2 + motivo; JSON inválido não trava) | `tests/Test-GuardHook.ps1` |
| AC-40 | Plugin e marketplace passam `claude plugin validate --strict` | comando + saída em `docs/VALIDACAO.md` |
| AC-41 | Instalação limpa (config isolada) pelo marketplace local: plugin instalado, 3 skills listadas | teste de instalação em `docs/VALIDACAO.md` |
| AC-42 | Execução real no PC de referência: setup-check, diagnose, relatório; apply/undo de uma mudança de usuário com o jogo fechado | `docs/VALIDACAO.md` |
| AC-43 | Revisão independente (contexto limpo, persona leiga + outro hardware) sem achado crítico aberto | `docs/VALIDACAO.md` |

## Premissas
- Windows 10/11 com Windows PowerShell 5.1.
- Python 3.9+ (instalado pelo setup via winget, com aprovação).
- Git disponível para o Claude Code.
- PresentMon 2.6.0 oficial (SHA-256 fixo, assinatura Intel).
- Benchmark embutido do Siege disponível no menu de gráficos.

## Eval
Ver `docs/VALIDACAO.md` (status por critério, com evidência).
