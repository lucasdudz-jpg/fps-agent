# Fase 0 — Preparação

Objetivo: deixar o PC pronto para medir com precisão, de uma vez, com o mínimo de interrupções.

1. `setup-check`. Itens possíveis:
   | Falta | O que dizer (1 linha) | Comando (depois do OK) |
   |---|---|---|
   | Python 3.9+ | "Programa gratuito que faz as contas das medições." | `setup -InstallPython` (winget, só para o usuário). Depois o Claude Code precisa ser reaberto. Sem winget: guiar o download em python.org (marcar **Add python.exe to PATH**). |
   | PresentMon | "Medidor de FPS oficial da Intel, usado por sites de review. Não instala nada: é 1 arquivo (~2 MB), baixado do GitHub da Intel, com assinatura conferida." | `setup -Download` |
   | Permissão de medição | "O Windows exige uma permissão para medir o FPS sem rodar como administrador. É 1 clique no UAC e vale depois de sair e entrar no Windows." | `setup -GrantEtw -Approval "<palavras do usuário>"` |
   | Siege não encontrado | Pergunte onde está instalado (loja e pasta). | — |
2. Peça **uma aprovação para os itens que faltam juntos** (diga o que é cada um; download = nome, origem, tamanho).
3. A permissão de medição só vale após sair/entrar no Windows. Se a Fase 2 vai pedir reinício mesmo, deixe para lá; senão peça:
   "Salve o que estiver aberto, saia da conta do Windows (Iniciar → seu nome → Sair) e entre de novo. Depois me chame de volta."
   Atualize `progresso.md` antes.
4. Quando a Fase 2 tiver mudanças de máquina (serviços, plano de energia), o `apply` cria um **ponto de restauração** com
   `"restorePoint": true` no plano. O Windows só cria 1 por 24 h: se já existir um recente, avise (a reversão continua pelo ledger).
5. Antes de qualquer BIOS: confirmar BitLocker (se ativo, o usuário anota a chave de recuperação em account.microsoft.com/devicekey).

Pronto quando `setup-check` mostrar `PRONTO: sim`.
