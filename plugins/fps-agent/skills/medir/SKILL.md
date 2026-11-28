---
name: medir
description: Mede o desempenho atual do PC no Rainbow Six Siege X com o benchmark do próprio jogo (FPS médio, 1% low, travadinhas, quem limita — placa de vídeo ou processador), sem mudar nada. Use quando o usuário só quiser saber quanto o PC faz no Siege, comparar antes/depois de uma troca de peça ou driver, ou conferir se algo piorou.
argument-hint: "[nome da medição, ex.: driver-novo]"
allowed-tools: PowerShell(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" setup-check*) PowerShell(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" analyze*) PowerShell(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" compare*) PowerShell(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" path*) Bash(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" setup-check*) Bash(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" analyze*) Bash(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" compare*) Bash(powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" path*)
hooks:
  PreToolUse:
    - matcher: "Bash|PowerShell|Write|Edit|MultiEdit|NotebookEdit"
      hooks:
        - type: command
          command: "powershell.exe -NoProfile -ExecutionPolicy Bypass -File \"${CLAUDE_PLUGIN_ROOT}/hooks/guard-hook.ps1\""
          timeout: 15
          onFailure: block
---

# FPS Agent — medir

Só mede, **não altera nada**. Português do Brasil, linguagem simples, primeira linha = o que fazer agora.

Comando base: `powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/tools/fpsagent.ps1" <comando>`

1. `setup-check`. Se faltar algo, siga `../otimizar/references/fase0-preparacao.md` (pede aprovação para downloads/permissão).
2. Lembre: limites de FPS desligados durante a medição (jogo e painel da placa de vídeo), programas pesados fechados,
   notebook na tomada.
3. `bench -Config <nome> -Runs 2` **em segundo plano**. Instrua com o modelo de benchmark de
   `../otimizar/references/comunicacao.md` (1 bipe = clicar em **Executar benchmark**; 3 bipes = fim).
4. Mostre por rodada: FPS médio, 1% low, travadinhas e quem limita, em 3–4 linhas, com o FPS que o próprio jogo mediu como conferência.
5. Se houver medição anterior (pastas em `<dados>\runs`), ofereça `compare` e explique o resultado com a regra estatística de
   `../otimizar/references/fase3-validacao.md` ("igual, dentro da variação" quando não for real).
6. Se o resultado sugerir problema (GPU ocupada < 80%, temperatura, limite de FPS ativo), ofereça `/fps-agent:otimizar`.

Com o jogo aberto, só os coletores de medição rodam. Nunca toque no processo do jogo (ver `../otimizar/references/seguranca.md`).
