Fonte(s): https://download.gigabyte.com/FileList/Manual/mb_manual_amd600series-bios_e_261019.pdf · https://www.gigabyte.com/WebPage/785/NVIDIA_resizable_bar.html · https://www.gigabyte.com/WebPage/162/8series-software-1-1.html · https://gigabyte.com/microsite/121/tech_qflash.htm · https://www.gigabyte.com/FileUpload/Global/WebPage/954/images/B550_A520%20BIOS_e_Web.pdf · https://www.intel.com/content/www/us/en/support/articles/000090831.html · Revisado em: 2026-11-28 · Validado em PC real: não

# BIOS Gigabyte (AORUS / GAMING X / EAGLE / UD) — AMD AM4/AM5 e Intel 12ª–15ª / Core Ultra

Placa detectada: **{MODELO_PLACA}** · BIOS atual: **{VERSAO_BIOS_ATUAL}** · Processador: **{MODELO_CPU}** · Memória: **{VELOCIDADE_RAM}**

> ⛔ **NÃO MEXA — estas opções precisam ficar exatamente como estão**
> **Secure Boot**, **TPM / Trusted Computing 2.0 / AMD fTPM / Intel PTT**, **SVM Mode** (AMD) ou **Intel Virtualization Technology / VT-d** (Intel) e, no Windows, a **Integridade de Memória**.
> O Rainbow Six Siege X exige Secure Boot + TPM 2.0 + Integridade de Memória (HVCI) para a ranqueada **Divisão Lendária (Legend Division)** ([fonte oficial da Ubisoft](https://www.ubisoft.com/en-us/game/rainbow-six/siege/news-updates/seasons/splitfire)), e a Integridade de Memória só funciona com a virtualização ligada. Atenção: na Gigabyte o **SVM Mode** fica no mesmo submenu do boost (seção 3) — **não toque nele**. Se alguma tela sugerir mudar isso, **pare e avise o agente**.

Nomes de menu podem variar conforme o modelo e a versão da BIOS. Na Gigabyte os menus principais são **Tweaker**, **Settings**, **System Info**, **Boot** e **Save & Exit**.

---

## 1. Entrar na BIOS
Objetivo: abrir a tela de configurações da placa-mãe (BIOS = o "painel" que liga antes do Windows).

1. Desligue o PC.
2. Ligue e aperte **Delete** várias vezes até aparecer a BIOS.
3. Se abrir o **Easy Mode** (tela simples), aperte **F2** para o **Advanced Mode** (tela completa).
4. Para salvar e sair: **F10** → **Yes**.
5. Para sair **sem** salvar: **Save & Exit → Exit Without Saving**.

Alternativa pelo Windows: Configurações → Sistema → Recuperação → **Inicialização avançada** → Reiniciar agora → Solução de problemas → Opções avançadas → **Configurações de Firmware UEFI**.

⚠️ Cuidados: só mude o item que o agente pediu. Na dúvida, saia sem salvar.
↩️ Como desfazer: **Exit Without Saving** — nada é gravado.

## 2. Ligar o perfil da memória (XMP / EXPO)
Objetivo: fazer a RAM rodar na velocidade da caixa ({VELOCIDADE_RAM}); sem isso ela fica mais lenta e o jogo perde FPS mínimo.

1. Advanced Mode (F2) → menu **Tweaker**.
2. AMD: **XMP/EXPO Profile** → **Profile1**.
   Intel: **Extreme Memory Profile (X.M.P.)** → **Profile1** (o nome pode variar — procure por "X.M.P.").
3. Não escolha opções "**Tweaked**" nem "**High Bandwidth / Low Latency**" (ajustes extras).
4. **F10** → Yes.
5. Conferir no Windows: Gerenciador de Tarefas → Desempenho → Memória → **Velocidade** perto de {VELOCIDADE_RAM}.

Em algumas placas o **Easy Mode** também mostra um atalho de **X.M.P./EXPO** — pode usar se aparecer.
⚠️ Cuidados: na primeira ligada a tela pode ficar **preta por 1–3 minutos** (DDR5 "treinando"). **Não desligue.** Se não ligar, veja a seção 6.
↩️ Como desfazer: Tweaker → XMP/EXPO Profile → **Disabled** → F10.

## 3. Conferir o boost do processador (Core Performance Boost / Turbo Boost)
Objetivo: garantir que o processador acelere sozinho quando o jogo pede. Desligado, ele fica preso na velocidade mínima de fábrica.

> Caso real (outra marca): **Core Performance Boost = Disabled** deixou um Ryzen 7 7800X3D travado em **4,2 GHz** em vez de ~5,0 GHz.

**AMD**
1. Advanced Mode → **Tweaker → Advanced CPU Settings**.
2. **Core Performance Boost** → **Auto** (ou **Enabled**).
3. F10 → Yes.

**Intel** (pode variar conforme o modelo — procure por **Intel(R) Turbo Boost Technology**)
1. Advanced Mode → **Tweaker → Advanced CPU Settings**.
2. **Intel(R) Turbo Boost Technology** → **Enabled** (ou **Auto**).
3. F10 → Yes.

Conferir: com o jogo rodando, Gerenciador de Tarefas → CPU → **Velocidade** acima de {CLOCK_BASE}.
⚠️ Cuidados: no mesmo submenu ficam **SVM Mode** e outras opções — **não mexa nelas**. Não mexa em **PBO** ou voltagens.
↩️ Como desfazer: volte o item ao valor da foto/anotação → F10.

## 4. Resizable BAR (Re-Size BAR / Smart Access Memory)
Objetivo: deixar o processador acessar toda a memória da placa de vídeo de uma vez. O ganho varia por jogo (pode ser zero no Siege) — o agente mede antes e depois.

Antes: o agente confirma que o Windows está em modo **UEFI** ({MODO_BIOS}). Se estiver "Herdado/Legacy", **não faça** esta seção.

1. **Boot → CSM Support** → confira que está **Disabled** (com Secure Boot ligado, já está assim).
2. **Settings → IO Ports → Above 4G Decoding** → **Enabled**.
3. Logo abaixo, **Re-Size BAR Support** → **Auto** (na Gigabyte "Auto" = ligado).
4. F10 → Yes.
5. Conferir: Painel de Controle NVIDIA → Ajuda → Informações do sistema → **Resizable BAR: Sim**.

⚠️ Cuidados: ligar/desligar CSM muda como o PC inicia; com Windows em modo antigo (Legacy/MBR) o PC não liga com CSM desligado — por isso o agente confere antes.
↩️ Como desfazer: **Re-Size BAR Support** → **Disabled** → F10. Não religue o CSM.

## 5. Atualizar a BIOS (Gigabyte Q-Flash)
Objetivo: instalar a BIOS {VERSAO_BIOS_NOVA}, que corrige bugs e melhora estabilidade/desempenho.

**Antes (obrigatório)**
1. Confirme o modelo **exato** e a **revisão** da placa: {MODELO_PLACA} (a revisão, ex. "rev. 1.0", vem impressa na placa e na caixa). BIOS de outra revisão pode estragar a placa.
2. Baixe **só** do site oficial: {LINK_SUPORTE} → Support → BIOS. Leia as notas: se pedirem uma versão intermediária antes, siga a ordem.
3. **Chave do BitLocker**: se o disco estiver criptografado, o Windows pode pedir a chave de recuperação depois da atualização. **Você** abre **account.microsoft.com/devicekey** (no celular ou em outro PC), confere se a chave deste PC aparece e anota no papel ou no celular. ⚠️ Nunca cole a chave no chat — ninguém (nem o agente) precisa vê-la.
4. 📸 **Só fotografar, NÃO alterar**: entre na BIOS e fotografe **cada tela** (Tweaker e submenus, Settings e submenus, Boot, Smart Fan). Saia com **Exit Without Saving**.
5. Pendrive em **FAT32**. Descompacte o .zip e coloque o arquivo da BIOS na **raiz** (fora de pastas).

**Durante**
1. Ligue o pendrive numa USB de trás.
2. Entre na BIOS e aperte **F8** (ou clique em **Q-Flash** no topo). Outra forma: aperte **End** na tela de inicialização.
3. Escolha **Update BIOS** → o pendrive → o arquivo.
4. Confirme. Espere terminar; o PC reinicia sozinho (pode demorar e ficar com tela preta).

**Depois**
1. A BIOS nova volta tudo para o **padrão de fábrica**. É normal.
2. **Ligue de novo o XMP/EXPO** (seção 2) — a atualização costuma desligar.
3. Confira **Core Performance Boost/Turbo** (seção 3) e **Re-Size BAR** (seção 4).
4. Compare com as fotos e reaplique **só** o que o agente indicar.
5. Se o Windows pedir a chave do BitLocker, digite a chave anotada.
6. Se o jogo ou o Windows disserem que Secure Boot ou TPM estão desligados, **não mexa sozinho**: avise o agente.

⚠️ Cuidados: **nunca desligue o PC nem tire o pendrive durante a atualização** — a Gigabyte avisa que isso pode estragar a placa.
↩️ Como desfazer / recuperar: muitas placas têm o botão **Q-Flash Plus** atrás (e uma porta USB marcada), que grava a BIOS com o PC desligado. O arquivo precisa ter um nome específico — siga o manual da {MODELO_PLACA}. Voltar para versão antiga só com orientação do agente.

## 6. Restaurar padrões se algo der errado
Objetivo: voltar a placa ao estado de fábrica quando o PC fica instável ou não liga.

**Se o PC liga, mas está instável**
1. Entre na BIOS → **Save & Exit → Load Optimized Defaults** (ou tecla **F7**, que na Gigabyte restaura o submenu atual) → Yes.
2. F10 → Yes. Depois religue só o que o agente pedir.

**Se não ligou depois de ativar XMP/EXPO**
1. Espere **3 minutos** com a tela preta — a DDR5 pode demorar no primeiro treino.
2. Se não ligar, desligue e ligue de novo. Muitas placas desistem do perfil sozinhas após algumas tentativas e ligam no padrão.
3. Se nada funcionar: **Clear CMOS** (apaga as configurações): PC desligado → botão **Clear CMOS** atrás da placa (se existir) ou o jumper **CLR_CMOS** indicado no manual (pode variar). Sem os dois: tire o cabo de energia, tire a bateria redonda da placa por 5 minutos e recoloque.

⚠️ Cuidados: para bateria ou jumper, PC **desligado e fora da tomada**. Tenha a chave do BitLocker à mão.
↩️ Como desfazer: reaplique os ajustes desejados olhando as fotos (seção 5).
