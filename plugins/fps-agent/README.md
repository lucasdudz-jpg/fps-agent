# fps-agent (plugin do Claude Code)

Especialista em desempenho para Rainbow Six Siege X no Windows. Faz o diagnóstico do PC, roda o benchmark do próprio jogo,
aplica otimizações reversíveis com aprovação do usuário e entrega um relatório de antes e depois. Respeita o anti-cheat e as
proteções que a ranqueada exige.

- `/fps-agent:otimizar`: jornada completa (preparação → diagnóstico → execução → validação → relatório)
- `/fps-agent:medir`: só mede
- `/fps-agent:desfazer`: mostra e reverte as mudanças

As ferramentas ficam em `tools/` (`fpsagent.ps1` é o ponto de entrada). As regras do diagnóstico estão em `tools/analyze/rules.py`,
a base de conhecimento em `knowledge/` e os manuais em `skills/otimizar/references/manuais/`. Os dados do usuário ficam em
`%LOCALAPPDATA%\FPSAgent`.

Instalar no Claude Code:
```
/plugin marketplace add lucasdudz-jpg/fps-agent
/plugin install fps-agent@fps-agent
```

Detalhes de instalação e uso: README da raiz do repositório.
