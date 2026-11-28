# Fase 2 — Execução

Princípio: o agente faz tudo o que for seguro e automatizável; o usuário só aprova, clica no UAC e faz o físico/BIOS.

## Lotes automáticos (`apply`)
1. Junte as `mudancas` dos achados **aprovados** num arquivo `<dados>\planos\plano-<nome>.json` (Write):
   ```json
   {
     "changeSet": "otimizacao-lote1",
     "approval": "<palavras exatas do usuário>",
     "restorePoint": true,
     "changes": [
       { "finding": "JOGO-02", "type": "ini", "spec": { "Section": "DISPLAY_SETTINGS", "Key": "VSync", "Value": "0" }, "description": "Desligar V-Sync" },
       { "finding": "BG-01", "type": "service", "spec": { "Name": "<nome do serviço>", "StartMode": "Disabled", "Stop": true }, "description": "Desativar <programa> (não usado)" }
     ]
   }
   ```
   Tipos: `ini` (Section/Key/Value — arquivo do jogo achado sozinho), `registry` (Path HKCU:\ ou HKLM:\, Name, Kind, Value),
   `powerplan` (Scheme GUID), `service` (Name, StartMode Disabled/Manual/Automatic, Stop), `localgroup` (só Performance Log Users).
   Para serviços de programas (BG-01), descubra o nome real no `inventory-*.json` (`servicos_terceiros`) e confirme que não é de
   anti-cheat/segurança (o código recusa de qualquer forma). Programas de inicialização: prefira desativar no próprio app.
2. `guard` (jogo fechado) → `apply -Plan <arquivo>`. Mudanças de usuário rodam direto; as de máquina pedem **1 UAC** ("clique
   em **Sim**"). Resultado por mudança: `applied` (ok, verificado), `verify_failed` (aplicou diferente: investigar),
   `apply_failed_rolled_back` (falhou e voltou sozinho), `recusado` (bloqueado pela lista de segurança ou erro).
3. Confirme com `diagnose` (o achado deve sumir ou virar ✅). Diga ao usuário o que mudou, em 1 linha cada.
4. Reinício: diga quando for necessário (serviços desativados, driver). Antes, atualize `progresso.md`.

## Lotes manuais (BIOS, painel da placa de vídeo, Windows)
1. Pegue o manual-base em `references/manuais/` (BIOS: `bios-<fabricante>.md` conforme `fabricante_placa` do diagnóstico;
   `nvidia.md`; `amd-intel-gpu.md`; `windows.md`) e **personalize**: troque os `{PLACEHOLDERS}` pelos dados reais (modelo da
   placa, versão da BIOS, velocidade da memória...), corte o que não se aplica e deixe só os passos deste caso.
2. Estrutura: o que vamos conseguir (1 linha) → antes de começar (fotos, chave do BitLocker) → passos numerados → como saber se
   deu certo → ⚠️ cuidados → ↩️ como desfazer.
3. BIOS: **só fotografar** as telas antes; mudar só o que foi combinado; nunca Secure Boot/TPM/virtualização. Se a BIOS for de outro
   fabricante ou os nomes não baterem, peça foto da tela e guie pela foto.
4. Atualização de BIOS: só se trouxer benefício concreto (ex.: correção de memória/estabilidade, suporte, boost desligado por
   versão antiga). Avise que normalmente não há volta para a versão anterior e que os ajustes voltam ao padrão (religar XMP/EXPO).
   Baixar só do site oficial do modelo exato; conferir o hash quando o fabricante publicar.
5. Depois: `diagnose` para confirmar (ex.: RAM-01 virou ✅) e `note -NoteId MC-xx -Title ... -Before ... -After ... -Status feito -Revert ...`.

## Downloads e instaladores (driver de chipset, etc.)
Só do site oficial; peça permissão com nome, origem e tamanho; confira a assinatura digital (`Get-AuthenticodeSignature`) antes de
abrir; o instalador e o UAC são do usuário. Registre com `note`.

## Ordem sugerida
Físico e Windows primeiro (monitor, cabo, taxa) → automático (lote 1) → BIOS (XMP/EXPO, boost) → painel da placa de vídeo → driver.
Uma variável por vez quando o ganho precisar ser atribuído; se o usuário preferir "tudo junto", aceite e avise que não dará para
separar o efeito de cada mudança.
