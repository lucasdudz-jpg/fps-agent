# Changelog

## 0.1.1 (2026-12-11)
- Sem conclusões tiradas só do PC de referência:
  - Reflex: o agente não recomenda mais "Ativado" em vez de "Ativado + Boost". O melhor modo varia por PC; ele sugere testar os
    dois no benchmark e manter o que medir melhor.
  - V-Sync: antes de propor desligar, o agente pergunta se o monitor está com G-SYNC/FreeSync. Com G-SYNC, V-Sync + Reflex é
    uma boa escolha (recomendada pela NVIDIA) e a decisão é do jogador.
  - Regra nova na skill: nunca narrar ganho ou "antes e depois" que não foi medido.
- Testes de regressão para esses casos.

## 0.1.0 — beta (2026-11-28)
- Primeira versão compartilhável. Consolida o FPS Agent validado em um PC real: Guard, ledger, captura, análise alinhada ao
  benchmark do jogo e estatística.
- Novidades em relação ao protótipo:
  - plugin com 3 skills;
  - motor de regras com 30 regras e PCs simulados;
  - inventário portátil: notebook, GPUs AMD/Intel, Windows em qualquer idioma, OneDrive, Steam/Ubisoft;
  - executor de lotes com 1 UAC;
  - desfazer por conjunto;
  - registro de mudanças manuais;
  - relatório final visual;
  - hook de segurança;
  - manuais de BIOS por fabricante;
  - setup que baixa e verifica o PresentMon e instala o Python.
