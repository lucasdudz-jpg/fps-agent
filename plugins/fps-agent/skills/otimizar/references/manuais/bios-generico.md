Fonte(s): https://www.intel.com/content/www/us/en/support/articles/000090831.html · https://www.asus.com/support/faq/1042256/ · https://www.asrock.com/support/BIOSUI.asp?cat=BIOS · Revisado em: 2026-11-28 · Validado em PC real: não

# BIOS — marca desconhecida, PC de marca (Dell, HP, Lenovo…) ou notebook

Equipamento detectado: **{FABRICANTE}** **{MODELO_PLACA}** · BIOS atual: **{VERSAO_BIOS_ATUAL}** · Tipo: **{TIPO_PC}** (desktop / notebook)

> ⛔ **NÃO MEXA — estas opções precisam ficar exatamente como estão**
> **Secure Boot**, **TPM / fTPM / PTT / Security Chip / Trusted Computing**, **virtualização** (SVM, AMD-V, Intel VT-x, VT-d, "Virtualization Technology") e, no Windows, a **Integridade de Memória**.
> O Rainbow Six Siege X exige Secure Boot + TPM 2.0 + Integridade de Memória (HVCI) para a ranqueada **Divisão Lendária (Legend Division)** ([fonte oficial da Ubisoft](https://www.ubisoft.com/en-us/game/rainbow-six/siege/news-updates/seasons/splitfire)), e a Integridade de Memória só funciona com a virtualização ligada. Se alguma tela sugerir mudar isso, **pare e avise o agente**.

Aqui os menus mudam muito de um aparelho para outro. Regra: **se não achar o nome exato, não procure "parecido" — pare e avise o agente.**

---

## 1. Entrar na BIOS
Objetivo: abrir a tela de configurações do aparelho (BIOS = o "painel" que liga antes do Windows).

Jeito que funciona em quase todo PC com Windows 11:
1. Configurações → Sistema → **Recuperação**.
2. Em **Inicialização avançada**, clique **Reiniciar agora**.
3. **Solução de problemas → Opções avançadas → Configurações de Firmware UEFI → Reiniciar**.

Teclas comuns na hora de ligar (aperte várias vezes): **Delete** ou **F2** (a maioria), **F10** (HP, às vezes depois de **Esc**), **F1/F2** (Lenovo; alguns têm um botão pequeno "Novo"). **F12** costuma abrir só o menu de boot, não a BIOS.
Salvar e sair: geralmente **F10**. Sair sem salvar: **Esc** → "Discard/Exit without saving".

⚠️ Cuidados: só mude o item que o agente pediu. Na dúvida, saia sem salvar.
↩️ Como desfazer: saia sem salvar — nada é gravado.

## 2. Perfil da memória (XMP / EXPO)
Objetivo: fazer a RAM rodar na velocidade da caixa ({VELOCIDADE_RAM}).

- **Notebook**: quase sempre **não tem** XMP/EXPO. A memória já roda na velocidade que o fabricante definiu. Não há o que fazer aqui.
- **PC de marca (Dell, HP, Lenovo, Positivo…)**: muitos também não têm. Se tiver, costuma se chamar **XMP**, **EXPO**, **Memory Profile** ou **DRAM Profile**.

Se existir:
1. Ache o item com um desses nomes.
2. Escolha **Profile 1** (ou o primeiro perfil).
3. **F10** para salvar.
4. Conferir: Gerenciador de Tarefas → Desempenho → Memória → **Velocidade**.

⚠️ Cuidados: na primeira ligada a tela pode ficar **preta por 1–3 minutos**. **Não desligue.**
↩️ Como desfazer: volte o item para **Disabled/Auto** → F10.

## 3. Boost do processador
Objetivo: garantir que o processador acelere quando o jogo pede (normalmente já vem ligado).

1. Procure por **Core Performance Boost** / **CPB** (AMD) ou **Turbo Boost** / **Intel Turbo Boost Technology** (Intel).
2. Deve estar **Enabled** ou **Auto**.
3. Notebook: em geral não aparece na BIOS — o boost é controlado pelo modo de energia (veja `windows.md`, seção 4) e pelo app do fabricante.

⚠️ Cuidados: não mexa em outras opções de processador ou voltagem.
↩️ Como desfazer: volte ao valor anotado → F10.

## 4. Resizable BAR
Objetivo: deixar o processador acessar toda a memória da placa de vídeo (ganho varia por jogo; o agente mede).

- Desktop: procure **Above 4G Decoding** e **Re-Size BAR Support** (ou **Smart Access Memory**) e deixe **Enabled/Auto**. Exige **CSM desligado** e Windows em modo UEFI ({MODO_BIOS}) — o agente confere antes.
- Notebook: normalmente **não tem opção**; quando o modelo suporta, vem ligado pela atualização de BIOS do fabricante.

⚠️ Cuidados: se o Windows estiver em modo "Herdado/Legacy", **não mexa** no CSM.
↩️ Como desfazer: Re-Size BAR → **Disabled** → F10.

## 5. Atualizar a BIOS
Objetivo: instalar a BIOS {VERSAO_BIOS_NOVA} do fabricante.

**Antes (obrigatório)**
1. Baixe **só** do site oficial do fabricante para o modelo **exato**: {LINK_SUPORTE}.
2. **Chave do BitLocker**: se o disco estiver criptografado, o Windows pode pedir a chave de recuperação depois da atualização. **Você** abre **account.microsoft.com/devicekey** (no celular ou em outro PC), confere se a chave deste PC aparece e anota no papel ou no celular. ⚠️ Nunca cole a chave no chat — ninguém (nem o agente) precisa vê-la.
3. 📸 **Só fotografar, NÃO alterar**: fotografe as telas da BIOS. Saia sem salvar.

**Durante**
- Notebook / PC de marca: use o **app oficial** do fabricante (ex.: Lenovo Vantage, HP Support Assistant, Dell SupportAssist, MyASUS) ou o instalador da página {LINK_SUPORTE}. **Notebook sempre na tomada**, bateria carregada.
- Desktop de marca desconhecida: use a ferramenta de atualização **dentro da BIOS** (menu Tool/Utilities), com pendrive FAT32 e o arquivo na raiz.
- Espere terminar. O aparelho reinicia sozinho, às vezes mais de uma vez.

**Depois**
1. Configurações podem voltar ao padrão. Religue o XMP/EXPO se existia.
2. Se o Windows pedir a chave do BitLocker, digite a chave anotada.
3. Se o jogo ou o Windows disserem que Secure Boot ou TPM estão desligados, **não mexa sozinho**: avise o agente.

⚠️ Cuidados: **nunca desligue, feche a tampa ou tire da tomada durante a atualização.**
↩️ Como desfazer: voltar versão nem sempre é possível; só com orientação do agente e do suporte do fabricante.

## 6. Restaurar padrões se algo der errado
Objetivo: voltar ao estado de fábrica quando o PC fica instável ou não liga.

1. Entre na BIOS → procure **Load Optimized Defaults**, **Load Setup Defaults**, **Restore Defaults** ou **Load UEFI Defaults** (teclas comuns: **F5**, **F6**, **F7** ou **F9** — aparece no rodapé da tela).
2. Salve com **F10**.
3. Desktop que não liga depois do XMP: espere 3 minutos; depois desligue e ligue de novo; se continuar, **Clear CMOS** (botão atrás ou jumper do manual, PC desligado e fora da tomada).
4. Notebook que não liga: **não abra**. Procure o suporte do fabricante.

⚠️ Cuidados: tenha a chave do BitLocker à mão.
↩️ Como desfazer: reaplique os ajustes desejados olhando as fotos.
