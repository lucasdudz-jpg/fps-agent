# Arquitetura

```
fps-agent/                         (repositório = marketplace)
├─ .claude-plugin/marketplace.json
├─ README.md                       instalação e uso (para jogadores)
├─ docs/                           SPEC, decisões, arquitetura, validação
├─ tests/                          suítes PowerShell + Python, PCs simulados (fixtures/)
└─ plugins/fps-agent/              (o que é instalado no Claude Code)
   ├─ .claude-plugin/plugin.json
   ├─ skills/
   │  ├─ otimizar/SKILL.md         jornada completa (fases 0–4) + references/ (fases, segurança, comunicação, catálogo, manuais/)
   │  ├─ medir/SKILL.md            só benchmark
   │  └─ desfazer/SKILL.md         status + reversão
   ├─ hooks/guard-hook.ps1         PreToolUse (escopo das skills) → GuardRules.ps1 (regras puras)
   ├─ knowledge/                   r6siege.md (chaves do .ini validadas), caso-referencia.md
   ├─ games/r6siege.json           processos, descoberta da instalação, anti-cheat, coletores permitidos
   └─ tools/
      ├─ fpsagent.ps1              ponto de entrada único (setup-check, setup, diagnose, bench, analyze, compare, apply, undo, note, status, report)
      ├─ lib/FpsCommon.ps1         pasta de dados, descoberta do jogo, Documentos real, PresentMon/Python
      ├─ diag/Get-Inventory.ps1    inventário somente leitura (JSON)
      ├─ safety/FpsSafety.psm1     Guard, ledger, handlers (ini/registry/powerplan/service/localgroup), restauração verificada
      ├─ safety/Invoke-FpsTask.ps1 executor de lote (direto ou elevado)
      ├─ bench/Invoke-Capture*.ps1 captura (PresentMon + nvidia-smi + WMI) e série com o benchmark do jogo
      └─ analyze/                  fpsmetrics.py (métricas/estatística), analyze.py (run/compare), rules.py (diagnóstico), report.py (relatório final)
```

## Fluxo de dados
```
Get-Inventory ──► inventory.json ──► rules.py ──► diagnostico.json/.md ──► (skill) plano.json ──► apply ──► ledger.jsonl
                                         ▲                                                          │
bench (PresentMon/WMI/nvidia-smi) ──► runs/<ts>_<config>/ ──► analyze.py run ──► summary.json ──────┤
                                                    └──► analyze.py compare ──► comparacao.json ────┤
note (manuais) ──► journal.jsonl ───────────────────────────────────────────────────────────────────┴──► report.py ──► relatorio-final.html
```

## Divisão de responsabilidades
| Quem | Faz |
|---|---|
| Código (determinístico, testado) | ler o PC, decidir achados, medir, estatística, aplicar/restaurar com verificação, bloquear o proibido |
| Modelo (skill) | conversar em linguagem simples, completar o que não dá para ler, montar o plano, personalizar manuais, interpretar e recomendar |
| Usuário | aprovar, clicar no UAC, clicar em "Executar benchmark", ações físicas e BIOS |

## Pasta de dados (`%LOCALAPPDATA%\FPSAgent`)
| Pasta / arquivo | Conteúdo |
|---|---|
| `snapshots/` | inventários e diagnósticos |
| `runs/` | capturas (manifest, presentmon.csv, gpu.csv, cpu.csv, summary.json, report.html) |
| `reports/` | comparações e relatório final |
| `backups/` | cópias de arquivos antes de alterar |
| `tasks/` | lotes e resultados do executor |
| `bin/` | PresentMon verificado |
| `ledger.jsonl` | mudanças automáticas |
| `journal.jsonl` | mudanças manuais |
| `progresso.md` | onde a jornada parou |
