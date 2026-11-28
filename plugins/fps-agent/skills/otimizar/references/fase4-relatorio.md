# Fase 4 — Relatório final

1. `diagnose -Bench "<pasta de uma rodada 'depois'>\summary.json"` → diagnóstico final (o relatório usa o primeiro e o último).
2. Escreva `<dados>\recomendacoes.md` (Write), curto, em linguagem simples:
   - **Limitações que ficaram** (o que não deu para medir ou fazer, e por quê).
   - **Próximos passos opcionais** (BIOS, upgrade), com ganho esperado + evidência.
   - **Upgrade** (só se fizer sentido): baseie em quem limita (LIM-01) e, se possível, no teste de teto da CPU. Pesquise preços
     atuais na hora (cite a data) e diga que é estimativa. Confira fonte de alimentação e espaço no gabinete.
   - **Manutenção**: rodar `/fps-agent:otimizar` de novo depois de patch grande do Siege, driver novo ou troca de peça.
3. `report -Extra "<dados>\recomendacoes.md"` (a comparação mais recente é usada; para outra, `-Compare <json>`).
4. Responda no chat, em até 8 linhas:
   - **Seu PC está perto do máximo?** Sim / Quase / Ainda não — e por quê, em 1 frase.
   - Antes → depois: FPS médio e 1% low (medidos), travadinhas.
   - O que foi feito (3–5 itens), o que ficou pendente.
   - Onde está o relatório (caminho completo) e ofereça abri-lo.
5. Devolva o que foi desligado só para medir (ex.: limite de FPS do usuário) e registre com `note`.

Critério do veredito (do diagnóstico): **Sim** = sem pendência alta/média que o agente ou o usuário possa resolver;
**Quase** = só pendências médias; **Ainda não** = alguma pendência alta. Sem benchmark = indefinido (não declare "sim" sem medir).
