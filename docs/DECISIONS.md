# Decisões de arquitetura (produto)

## P-001 — Formato: plugin do Claude Code com marketplace no próprio repositório
- **Alternativas:** skill avulsa (copiar pasta), repositório para clonar e abrir como projeto, servidor MCP próprio.
- **Escolha:** plugin. Um único pacote leva as skills, os scripts, o conhecimento e o hook de segurança. A instalação são 2 comandos
  e há atualização versionada. Um `CLAUDE.md` de plugin não é carregado, então as regras vivem nas skills. MCP próprio seria
  complexidade sem ganho: as ferramentas são scripts locais.
- **Consequência:** exige Claude Code com suporte a plugins e git; usuários do claude.ai web não têm acesso (o produto é local de qualquer forma).

## P-002 — Distribuição: GitHub público (decisão do usuário)
Sem dados pessoais no pacote. Histórico limpo num repositório novo; o projeto original continua como laboratório privado.
Publicar só com o OK explícito do usuário.

## P-003 — Diagnóstico por regras determinísticas (`rules.py`) em vez de o modelo interpretar o inventário bruto
- **Por quê:**
  - o mesmo PC sempre gera o mesmo diagnóstico;
  - cada regra é testável com PCs simulados;
  - o nível de evidência é explícito;
  - o modelo fica com o que só ele faz bem: conversar, completar o que não dá para ler e personalizar manuais.
- **Risco:** regras novas exigem código. Mitigação: catálogo documentado e testes por cenário.

## P-004 — Dados em `%LOCALAPPDATA%\FPSAgent`, não em `${CLAUDE_PLUGIN_DATA}`
`CLAUDE_PLUGIN_DATA` é apagado ao desinstalar o plugin. O ledger é o que permite desfazer mudanças no sistema, então precisa
sobreviver à desinstalação. `FPSAGENT_DATA` continua como override (testes).

## P-005 — Python como dependência (instalado via winget com aprovação)
- **Alternativa:** reescrever a análise em PowerShell, sem dependência.
- **Por que não agora:** a estatística (Welch, beta incompleta) e as métricas já estão validadas com 26 testes e exemplo calculado
  à mão. Reescrever traria risco de regressão.
- **Custo:** um passo de preparação. `Get-FpsPython` executa cada candidato, porque o atalho da Microsoft Store pode ser Python de
  verdade ou só um redirecionamento para a loja.

## P-006 — Coletor de CPU via WMI em vez de typeperf
O typeperf usa nomes de contador localizados: "\Processor Information" não existe num Windows em português. Os nomes de classe WMI
não mudam com o idioma. Os CSVs antigos continuam legíveis.

## P-007 — Mudanças: lote único com separação usuário/máquina (`apply`)
- Mudanças de usuário (HKCU, `.ini`) rodam sem elevação, para não cair no hive do administrador quando ele é outra conta.
- As de máquina rodam num processo elevado único (1 UAC), com a pasta de dados passada por parâmetro.
- `apply`/`undo`/`setup` ficam fora do `allowed-tools`, então o Claude Code pede confirmação: um portão humano extra.

## P-008 — Hook de segurança no escopo da skill (frontmatter), não global
Um hook global rodaria um PowerShell a cada comando em todas as sessões do usuário, mesmo fora do Siege. No escopo da skill ele só
custa enquanto o FPS Agent está em uso. As regras ficam em `GuardRules.ps1`, uma função pura e testada. JSON inválido não trava a
sessão: o FpsSafety continua protegendo.

## P-009 — NVIDIA App (servidor de agentes): só leitura do status do driver
O servidor local expõe 12 ferramentas (conferido no PC de referência). Nenhuma controla limite de FPS, Shader Cache ou vibração.
`set_game_optimization` pode baixar a escala de renderização, o que viola a regra de clareza. As ferramentas de overlay/captura
ficam fora por causa do anti-cheat. Usamos só `nvapp_client_get_driver_status`, e só com o jogo fechado. O servidor não tem
autenticação, o que fica registrado como observação de segurança.

## P-010 — Skills externas: nenhuma incorporada como código
- **Avaliados:** skills.sh, anthropics/skills e "otimizadores de PC" do GitHub.
- **Achados:**
  - os otimizadores aplicam mitos (MPO, timer resolution, debloat, Ultimate Performance);
  - um deles sugere desligar a Integridade de Memória, o que tira o jogador da ranqueada;
  - os instaladores usam `irm | iex`.
- **Aproveitado:** só ideias de apresentação (ranking de correções, aprovação antes de aplicar) e ferramentas de autoria
  (`skill-creator`, `robust-project`, `claude plugin validate`/`eval`).

## P-012 — Registro: lista de PERMISSÃO + caminho malformado recusado (revisão independente C1)
A lista de bloqueio sozinha era contornável com barra dupla no caminho, porque o .NET junta as barras e abre a chave protegida.
Também faltavam alvos de segurança (firewall, BitLocker, mitigações).
- **Agora:** o caminho com `\\`, `/` ou espaço nas pontas é recusado.
- Só podem ser alteradas as chaves que o produto usa: GameBar, GameConfigStore, GameDVR, UserGpuPreferences, StartupApproved e
  as raízes de teste. A lista de bloqueio continua como segunda camada.
- Regra nova exige incluir a chave na lista e criar um teste.

## P-013 — Hook mais amplo e verificável (revisão C3)
- Padrões multilinha (`(?s)`).
- Qualquer leitura "por dentro" do processo do jogo ou do anti-cheat é bloqueada (`-Module`, `.Path`, `Win32_Process`...), além
  de parar ou alterar esses serviços em qualquer ordem do pipeline.
- Também bloqueados: firewall, `regedit /s`, `[Registry]::SetValue`, apagar a pasta de dados.
- Ferramentas Write/Edit não podem tocar `GameSettings.ini`, ledger, journal nem backups.
- Um erro do próprio hook **bloqueia** (`onFailure: block`).
- O comando `canary` prova, no início da jornada, que o hook está ativo. Validado no Claude Code real: o canário foi bloqueado.

## P-014 — Coletas "só com jogo fechado" checam jogo **e** anti-cheat, falhando fechado (revisão C2)
O inventário consultava o servidor do NVIDIA App com o jogo aberto, o que aconteceu no PC de referência durante o
desenvolvimento.
- **Agora:** `Test-FpsGameOrAnticheatActive` olha os processos e serviços bloqueantes do perfil. Erro na checagem conta como
  "aberto".
- Com o jogo ou o anti-cheat aberto, o teste de boost e a consulta ao NVIDIA App ficam "não verificados".

## P-011 — Benchmark: embutido do jogo, aquecimento + 2 rodadas, análise alinhada
- **Validado no PC de referência:** o ruído é < 1% com o alinhamento no pico de carregamento.
- **2 rodadas:** pedido do usuário-piloto, viável porque o ruído é baixo. O piso estatístico é 2 por grupo.
- **Rota a pé:** só como alternativa (mais ruído humano).
