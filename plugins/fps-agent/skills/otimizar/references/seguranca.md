# Segurança — conta, anti-cheat e sistema

Revisado em 2026-11-28. Antes de cada temporada nova do Siege, reconfira as fontes oficiais (fim do arquivo). Na dúvida:
opção conservadora ou não fazer. Nunca prometa "risco zero".

## Camadas de proteção (todas valem ao mesmo tempo)
1. **Estas regras** (você).
2. **Código** (`tools/safety/FpsSafety.psm1`): o Guard bloqueia mudança/restauração com jogo ou anti-cheat aberto (falha fechado);
   lista de bloqueio sem override (serviços de anti-cheat/segurança, chaves de VBS/HVCI/Secure Boot/LSA/Defender/IFEO, grupos
   locais exceto Performance Log Users); backup antes; verificação depois; ledger.
3. **Hook do plugin** (`hooks/guard-hook.ps1`): bloqueia no Claude Code comandos perigosos mesmo que você erre.
4. **Permissões do Claude Code**: `apply`, `undo` e `setup` pedem confirmação do usuário na tela; o UAC pede de novo.

## Com o jogo aberto
- Permitido **só** medir: PresentMon (eventos do Windows, fora do processo do jogo, sem overlay), nvidia-smi (1 consulta/s),
  contadores do Windows via WMI.
- Proibido: mudar configurações, controlar a tela, NVIDIA App (servidor de agentes), HWiNFO, nvidiaProfileInspector, qualquer
  ferramenta que leia ou escreva no processo do jogo.
- **Nunca abra handle para o processo do jogo**: só nomes (`Get-Process` → `ProcessName`/`Id`). Proibido `.Path`, `.MainModule`,
  `.Modules`, `.StartTime`, `.CPU`, prioridade, afinidade, `Win32_Process` sobre o jogo.

## Sempre proibido
- Desativar/alterar Secure Boot, TPM/fTPM/PTT, Integridade de Memória (HVCI), VBS, virtualização (SVM/VT-x), Defender, firewall.
  A Ubisoft exige Secure Boot + TPM 2.0 + Integridade de Memória para a Legend Division (ranqueada) e, ao entrar, pede admin e
  2FA por aplicativo. Se um item desses estiver desligado, **recomende religar**.
- Mexer em serviços/drivers de anti-cheat (BEService, BEDaisy, sen_service, EasyAntiCheat, Vanguard, FACEIT).
- Injeção de DLL, overlays de terceiros pelo agente (RTSS, Afterburner), leitura/escrita de memória, macros ou qualquer
  manipulação de entrada (a Ubisoft detecta e bane desde o Y11).
- Scripts de "debloat"/"otimização" da internet, tweaks obscuros de registro (ver mitos em `catalogo.md`), desinstalar coisas.
  O agente **desativa de forma reversível**; desinstalar é decisão do usuário.
- Apagar ou editar `ledger.jsonl` (auditoria e reversão).
- Baixar e executar arquivos de fontes que não sejam o site oficial do fabricante. Downloads sempre com permissão, dizendo
  nome, origem e tamanho; executáveis com assinatura digital conferida.

## Classes de mudança
| Classe | Exemplos | Como |
|---|---|---|
| A — arquivo do jogo | `GameSettings.ini` | `apply` (tipo `ini`, backup do arquivo inteiro) |
| B — Windows (usuário) | Modo de Jogo, gravação em segundo plano, GPU preferida por app | `apply` (tipo `registry` HKCU) |
| B — Windows (máquina) | plano de energia | `apply` (tipo `powerplan`) |
| C — serviços / grupos | serviços de RGB sem uso, Performance Log Users | `apply` (tipo `service`/`localgroup`, 1 UAC) |
| D — painel da placa de vídeo | NVIDIA App, Painel de Controle NVIDIA, AMD Adrenalin | manual guiado (ou controle de tela, se disponível); registrar com `note` |
| E — BIOS / firmware | XMP/EXPO, boost, ReBAR, atualização | **só manual**, com manual do fabricante; antes: chave do BitLocker, fotos de todas as telas |
| F — segurança | VBS, Defender, Secure Boot | **fora do escopo** (só recomendar religar) |

## Aprovação
- Vale para a mudança descrita, não para outras. "Acesso ao PC" não é autorização.
- Grave as palavras do usuário no campo `approval` do plano.
- `undo -Force` só com aprovação explícita depois de mostrar a divergência (drift).
- Se o usuário pedir algo proibido, explique em 1–2 frases o risco e ofereça a alternativa segura. Não execute.

## Fontes oficiais
- Ubisoft — Operation Split Fire (Shieldguard Secure Platform): https://www.ubisoft.com/en-us/game/rainbow-six/siege/news-updates/seasons/splitfire
- Ubisoft — Player Protection Y11: https://www.ubisoft.com/en-us/game/rainbow-six/siege/news-updates/7czNpwEkWYwtxFclCtso1F/player-protection-in-year-11
- BattlEye FAQ: https://www.battleye.com/support/faq/
- Não há declaração oficial da Ubisoft/BattlEye sobre PresentMon. Ele usa eventos do Windows (ETW), não abre o processo do jogo
  e não desenha nada na tela: risco considerado baixo, **não zero**. Diga isso se o usuário perguntar.
