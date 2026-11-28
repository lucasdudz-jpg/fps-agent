---
name: desfazer
description: Mostra e desfaz as mudanças que o FPS Agent fez no PC (configurações do jogo, Windows, serviços), uma a uma ou todas, voltando ao estado anterior com verificação. Use quando o usuário quiser reverter otimizações, ver o que foi alterado, ou se algo ficou estranho depois das mudanças.
argument-hint: "[tudo | nome da mudança]"
allowed-tools: PowerShell(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" status*) PowerShell(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" guard*) PowerShell(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" path*) Bash(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" status*) Bash(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" guard*) Bash(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" path*)
hooks:
  PreToolUse:
    - matcher: "Bash|PowerShell|Write|Edit|MultiEdit|NotebookEdit"
      hooks:
        - type: command
          command: "powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"${CLAUDE_PLUGIN_ROOT}/hooks/guard-hook.ps1\""
          timeout: 15
          onFailure: block
---

# FPS Agent — desfazer

Português do Brasil, linguagem simples, primeira linha = o que fazer agora.
Comando base: `powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" <comando>`

1. `status` → liste para o usuário, em linguagem simples, o que está **ativo** (status `applied`) e os registros manuais.
   Agrupe por conjunto (`ChangeSet`). Não mostre IDs a não ser que ele peça.
2. Pergunte o que desfazer (tudo, um conjunto ou um item), com a recomendação. Se ele já disse ("desfaz tudo"), siga.
3. `guard` → o jogo e o anti-cheat precisam estar fechados.
4. `undo -All` / `undo -ChangeSet <nome>` / `undo -Id <id>`. Mudanças de máquina pedem 1 UAC ("clique em **Sim**").
   Resultado: `restored` (voltou e foi conferido), `already_restored`, `restore_verify_failed` (voltou diferente — explique e
   investigue), `recusado` (motivo na mensagem).
5. Se aparecer "estado atual difere do que foi aplicado" (alguém/algum programa mudou depois): mostre o que mudou e só use
   `-Force` com aprovação explícita.
6. Mudanças **manuais** (BIOS, painel da placa de vídeo, driver) não voltam sozinhas: use o "como desfazer" registrado (`status`
   mostra) e guie passo a passo. Ponto de restauração do Windows é o último recurso (Painel de Controle → Recuperação).
7. Depois: ofereça medir de novo (`/fps-agent:medir`) para confirmar que ficou como antes.

Nunca apague `ledger.jsonl` nem arquivos de backup: são o que permite desfazer.
