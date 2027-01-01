# Punchi Dock Quickshell

<p align="center"><img src="assets/icons/punchi-dock-quickshell.svg" width="120" alt="Logo do Punchi Dock Quickshell"></p>

<p align="center"><strong>Um dock animado, um menu de aplicativos e um painel superior opcional para o KDE Plasma.</strong></p>

[English](README.md) · [Español](README.es.md) · [Português (Brasil)](README.pt_BR.md) · [Deutsch](README.de.md)

[Início rápido](#início-rápido) · [Recursos](#recursos) · [PunchiSound](#punchisound) · [Capturas de tela](#capturas-de-tela) · [Compatibilidade](#compatibilidade)

O Punchi funciona junto com o **KDE Plasma 6 e o KWin no Wayland**. Comece pelo dock e ative o painel superior, os controles de áudio ou o alternador circular de janelas quando quiser. O Plasma mantém seus painéis e serviços de sessão.

> [!WARNING]
> **Em desenvolvimento.** Ainda não há uma versão estável. Recomendamos experimentar o Punchi antes de instalar. É preciso usar uma sessão do Plasma no Wayland. O projeto não oferece suporte ao X11 nem a outros ambientes de trabalho.
>
> [Ambientes testados](docs-public/getting-started/compatibility.md) · [Limitações conhecidas](docs-public/troubleshooting.md#known-limitations)

> [!NOTE]
> **Feito com carinho para a comunidade.** O Punchi leva o plasmoide [Punchi Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered) além das possibilidades de um widget do Plasma. Dizem que os docks saíram de moda, assim como o punchi punchi. Só o Windows se esqueceu deles. O Linux jamais esquecerá.
>
> **Linux para todos!**

<p align="center"><img src="assets/demo/dock-magnification.webp" width="880" alt="Ícones ampliados e prévia de janela ao vivo com botão de fechar"></p>

<p align="center"><em>O dock amplia os ícones sob o ponteiro e mostra uma prévia ao vivo dos aplicativos com uma única janela. Gravação no Fedora 45 com Plasma e KWin 6.8.4 e Quickshell 0.2.1 no Wayland. Os aplicativos fixados foram personalizados.</em></p>

## Início rápido

Você precisa do Git para baixar o projeto e de uma versão do Quickshell compatível com o Qt da sua distribuição. Abra o terminal com sua conta de usuário normal e execute os comandos abaixo.

```bash
git clone https://github.com/PunchiSoft/punchi-dock-quickshell.git
cd punchi-dock-quickshell
./scripts-user/setup.sh
```

O menu do assistente aparece em inglês ou espanhol. Os números das opções são os mesmos nos dois idiomas.

1. Selecione **[5] Check runtime and build dependencies** para verificar as dependências. Se faltar algum pacote, consulte o [guia de instalação](docs-public/getting-started/install.md).
2. Escolha **[3] Try it without installing** para testar sem instalar. O assistente compila o Punchi e abre um perfil de teste separado. Suas preferências salvas são preservadas.
3. Para instalar na sua conta, abra o assistente de novo e selecione **[1] Install or update**. Use **[4] Start the dock** para iniciar o Punchi.

Para atualizar o código, escolha **[6] Check for updates** antes de executar **[1]** novamente. A opção **[7] Uninstall** permite manter suas preferências ao desinstalar. [Como encerrar o Punchi e restaurar o KDE](docs-public/features/desktop-integration.md#restoring-the-kde-interface)

**Idiomas.** O Punchi detecta o idioma do sistema. Em **Configurações → Geral → Idioma**, você pode escolher português do Brasil, inglês, espanhol latino-americano ou alemão. A ajuda detalhada e os guias técnicos estão em inglês.

## Recursos

Clique com o botão direito no ícone do PunchiMenu no dock e escolha **Configurar PunchiDock**. Clique em **Aplicar** para salvar as alterações sem fechar a janela.

| Quero… | Por onde começar |
| --- | --- |
| Abrir aplicativos e gerenciar janelas | Fixe e reordene os ícones no [dock](docs-public/features/applications-and-windows.md), veja as prévias ao vivo e clique com o botão direito para acessar documentos recentes. Arraste arquivos para um aplicativo compatível para abri-los. |
| Navegar pelas pastas | Adicione uma pasta em **Configurações → Itens**. Escolha [Grade, Lista, Detalhes ou Leque](docs-public/features/containers.md) e explore as subpastas. Você também pode adicionar os aplicativos recentes. |
| Encontrar um aplicativo | Abra o [PunchiMenu](docs-public/features/punchimenu.md) em tela cheia e digite para pesquisar. Organize os aplicativos por nome, categoria ou na ordem que preferir. Você pode configurar um atalho global. |
| Ajustar o dock às minhas telas | Em **Configurações → Dock**, escolha as telas, a posição na parte inferior ou nas laterais, o tamanho, a ampliação e a visibilidade. Também é possível [reduzir as animações](docs-public/features/appearance-and-motion.md). |
| Alternar janelas com Alt+Tab | Ative o [Punchi Radial](docs-public/features/desktop-integration.md#punchi-radial-window-switcher) em **Configurações → Janelas → Alternador de janelas** e clique em **Aplicar**. O KWin mantém o alternador quando você fecha o Punchi. Desative a opção no mesmo lugar para restaurar o estilo anterior. |
| Ver atualizações ou controlar a reprodução | O [dock](docs-public/features/media-and-updates.md) mostra o número de atualizações no Discover, inclui a lixeira e oferece controles para reprodutores compatíveis. |
| Guardar minhas configurações | Exporte e importe [perfis com prévia](docs-public/configuration/profiles.md). Em **Geral**, você pode iniciar o Punchi automaticamente com o Plasma. |

### Painel superior e Central de controle

O painel vem desativado. Em **Configurações → Painel**, ative **Mostrar painel superior** e clique em **Aplicar**.

- **Relógio.** Consulte a previsão do tempo, o calendário com feriados, o desempenho do sistema e os perfis de energia. Alterne entre áreas de trabalho virtuais pelas prévias.
- **Central de controle.** Gerencie Wi-Fi, ponto de acesso, modo avião, Bluetooth, brilho e volume. Fixe atalhos e escolha quais controles aparecem no painel.
- **Notificações.** Ative **Não perturbe** pelo painel. O Plasma mantém o histórico de notificações. Se não houver um servidor de notificações ativo, você pode habilitar o servidor alternativo do Punchi.
- **Som.** Abra o indicador de volume para [escolher dispositivos ou ajustar o volume de cada aplicativo](docs-public/features/top-panel.md#sound-detail-and-volume-indicator).
- **Bandeja do sistema.** Escolha quais ícones ficam sempre visíveis, quais ficam ocultos e quais aparecem ao [expandir a bandeja](docs-public/features/top-panel.md#third-party-tray-strip).

### PunchiSound

<p align="center"><img src="assets/demo/punchisound-presets.webp" width="688" alt="Rolagem pelas cinco linhas visíveis da lista de predefinições do PunchiSound na interface em espanhol"></p>

[Ver a demonstração das predefinições · WebM · 7 s · sem áudio](assets/demo/punchisound-presets.webm)

Abra **Relógio → Mídia**. Escolha o reprodutor, controle a reprodução e acompanhe o espectro de áudio em tempo real. Em **Configurações → Painel → Relógio e painel**, escolha o visual clássico ou a capa do álbum na lateral.

1. Ative o **PunchiSound** para ajustar a saída de áudio atual. O processamento vem desativado. Trocar de reprodutor mantém a mesma saída.
2. Escolha uma das **14 predefinições** ou ajuste as **seis bandas** para criar uma curva personalizada.
3. Para adicionar um efeito, ative **Modo de som**. Escolha **Auto, Música, Cinema, Jogos, Voz ou Noite** e ajuste a **Intensidade**. Desative o modo para manter apenas o equalizador.

O equalizador requer PipeWire e fica indisponível em máquinas virtuais. Se o Punchi detectar um conflito com outro equalizador, o processamento será suspenso.

O Punchi lembra as configurações de cada saída. Com o equalizador ativo, a transição entre modos leva 40 ms e mantém a conexão do PipeWire. A **Antissaturação inteligente** limita os picos digitais nos modos de som. O indicador não mede o volume que chega aos seus ouvidos. Em **Configurações → Geral → Avisos e alertas**, você controla os avisos ao ativar um modo pela primeira vez e ao ultrapassar 100% do volume.

[Mais sobre o painel, o reprodutor e o áudio](docs-public/features/top-panel.md#clock-well--telemetry-balloon)

## Capturas de tela

<p align="center"><img src="assets/demo/top-panel-media.webp" width="820" alt="Aba Mídia com espectro do PipeWire, barra de progresso e controles de reprodução"></p>

<p align="center"><em>Aba Mídia com espectro ao vivo e barra de progresso ondulada. Gravação de 15/12/2026 no Fedora 45 com Plasma e KWin 6.8.4 e Quickshell 0.2.1 no Wayland.</em></p>

<p align="center">
  <img src="assets/screenshots/top-panel-dashboard.png" width="430" alt="Visão geral com previsão do tempo, calendário, estado do sistema e perfil de energia">
  <img src="assets/screenshots/top-panel-control-centre.png" width="280" alt="Central de controle com Wi-Fi, Bluetooth, brilho, volume e mídia">
</p>

<p align="center">
  <img src="assets/screenshots/top-panel-performance.png" width="430" alt="Uso de CPU, RAM, GPU NVIDIA e disco">
  <img src="assets/screenshots/top-panel-desktops.png" width="430" alt="Quatro áreas de trabalho virtuais com prévias e lista de janelas">
</p>

<p align="center"><em>Visão geral, Central de controle, desempenho e áreas de trabalho no Fedora 45 com Plasma 6.8.4 no Wayland em 15/12/2026. O nome do computador, a cidade e a rede Wi-Fi foram ocultados.</em></p>

<p align="center"><img src="assets/demo/menu-overview.webp" width="880" alt="PunchiMenu em tela cheia com pesquisa e grade de aplicativos"></p>

<p align="center"><em>Navegação e pesquisa instantânea no PunchiMenu em tela cheia. Gravação de 15/12/2026 no Fedora 45 com uma seleção personalizada de aplicativos.</em></p>

<p align="center"><img src="assets/demo/punchimenu-context.webp" width="640" alt="Menu de contexto do PunchiMenu com aplicativos e ações do dock"></p>

<p align="center"><em>Um clique com o botão direito no ícone de menu mostra os aplicativos instalados e as ações do dock. Gravação de 13/11/2026 no Fedora 44.</em></p>

<p align="center"><img src="assets/screenshots/dock-window-preview.png" width="760" alt="Prévia de janela ao vivo no dock com botão de fechar"></p>

<p align="center"><img src="assets/screenshots/settings-general.png" width="240" alt="Configurações de tamanho, ampliação e posição"> <img src="assets/screenshots/recent-applications-grid.png" width="260" alt="Aplicativos recentes em grade"> <img src="assets/screenshots/fan-view.png" width="110" alt="Pasta pessoal na visualização em leque"> <img src="assets/screenshots/context-system-settings.png" width="180" alt="Menu de contexto do KDE no ícone das configurações do sistema"></p>

<p align="center"><em>Prévia de janela de 15/12/2026 no Fedora 45 com Plasma 6.8.4. Configurações, pastas e menu de contexto do KDE de 11/11/2026 no Fedora 44 com Plasma 6.8.2. O dock e o painel seguem o tema ativo do Plasma.</em></p>

[Mais capturas e observações](assets/screenshots/README.md) · [Gravações de demonstração](assets/demo/README.md)

## Documentação

A [documentação](docs-public/README.md) está em inglês. Cada página indica quais recursos já estão disponíveis, quais estão em desenvolvimento, quais aguardam validação e quais estão planejados.

| Assunto | Guia |
| --- | --- |
| Instalar, iniciar, encerrar e desinstalar | [Primeiros passos](docs-public/getting-started/README.md) |
| Conhecer as funções | [Recursos](docs-public/features/README.md) |
| Alterar configurações, modos e perfis | [Configuração](docs-public/configuration/README.md) |
| Entender a integração com o KDE | [Arquitetura](docs-public/architecture/README.md) |
| Compilar, testar e revisar | [Desenvolvimento](docs-public/development.md) |
| Investigar falhas de inicialização e avisos | [Solução de problemas](docs-public/troubleshooting.md) |
| Consultar os planos do projeto | [Roteiro](docs-public/roadmap.md) |
| Preparar uma versão | [Versionamento](docs-public/versioning.md) |

**Primeira versão beta, ainda não publicada.** A versão prevista é **0.2.0-beta.1**. Ainda não há uma tag nem uma versão publicada no GitHub. O [histórico de alterações](CHANGELOG.md) reúne as novidades em `Unreleased`.

[Créditos](NOTICE.md) · [Licença](LICENSE) · [Alterações](CHANGELOG.md) · [Segurança](SECURITY.md) · [Como contribuir](CONTRIBUTING.md) · [Suporte](SUPPORT.md)

## Requisitos, RAM e GPU

- **Memória do sistema.** Mínimo de 4 GiB. Recomendamos 8 GiB ou mais para várias telas, prévias ao vivo, espectro de áudio ou compilação em paralelo.
- **Consumo observado.** Em uma sessão do Fedora com Wayland, o Punchi e seus processos auxiliares usaram cerca de 232 MiB de memória proporcional (PSS) ao iniciar e entre 282 e 296 MiB após 11 horas. O consumo depende do hardware e dos recursos ativos.
- **Gráficos e áudio.** O Qt Quick usa a GPU para desenhar e animar a interface. O PunchiSound processa o áudio na CPU.

## Compatibilidade

O projeto foi validado no Fedora 44 e no Fedora 45. Os testes no Fedora 45 incluem verificações automatizadas sem sessão gráfica e uso diário no Wayland com KDE Plasma 6.8.4, KWin 6.8.4, Qt 6.11.2 e Quickshell 0.2.1. No Arch Linux, CachyOS e Debian 13.7 KDE, a compilação e a inicialização foram verificadas parcialmente. Ainda faltam testes de uso prolongado e uma inspeção visual completa nesses sistemas.

O Quickshell usa APIs privadas do Qt. A versão instalada do Qt precisa corresponder à usada para compilar o Quickshell. Consulte a [tabela de compatibilidade](docs-public/getting-started/compatibility.md).

## Desenvolvimento

```bash
cmake --preset dev
cmake --build --preset dev
ctest --preset headless
```

`ctest --preset headless` executa os testes com os rótulos `unit` e `qml` sem sessão gráfica. O GitHub Actions usa `scripts-dev/ci-headless.sh` no Fedora 45. A suíte completa inclui testes com o rótulo `session` que requerem uma sessão ativa do KDE Plasma com KWin no Wayland.

[Regras do projeto](AGENTS.md) · [Fluxo de contribuição e evidências](CONTRIBUTING.md) · [Guia de desenvolvimento](docs-public/development.md)

## Como funciona

`shell.qml` reúne os módulos ativos. As interfaces ficam em `modules/` e os componentes compartilhados em `components/`. Os serviços em `services/` coordenam dados e ações. Os adaptadores em `adapters/kde/` se comunicam com o ambiente de trabalho e propagam as mudanças de estado de volta à interface.

```mermaid
flowchart TD
    Root["shell.qml"] --> Modules["modules/<br/>dock, topbar, menu, recent, folders, settings"]
    Modules --> Components["components/"]
    Modules --> Services["services/"]
    Services --> Adapters["adapters/kde/"]
    Adapters --> Native["Punchi.Kde e punchi-window-state"]
    Native --> Desktop["KDE Frameworks, KWin, Wayland"]
    Services -. "estado reativo" .-> Modules
```

[Arquitetura e dependências](docs-public/architecture/overview.md)

O idioma de origem é o inglês. Os catálogos do Qt para `es`, `pt_BR` e `de` traduzem os textos de QML, JavaScript e C++. As alterações nas configurações atualizam as interfaces abertas.

## Autoria e apoio ao desenvolvimento

A PunchiSoft desenvolve o Punchi Dock Quickshell com o apoio de agentes de IA na implementação, revisão e documentação. O mantenedor continua responsável pelas alterações, pela validação e pelo conteúdo publicado.

## Origem e créditos

O [Punchi Dock Remastered](https://github.com/PunchiSoft/punchi-dock-remastered) é a base do dock, dos itens, das animações e das interações desta versão integrada ao KDE e ao KWin. O projeto [`plasma-workspace`](https://invent.kde.org/plasma/plasma-workspace) do KDE serviu de referência de design e funcionalidade exclusivamente para a bandeja e os controles rápidos do painel superior. Consulte [NOTICE.md](NOTICE.md) para conhecer os créditos do código e dos recursos reutilizados.

## Licença

GPL-3.0-or-later. Consulte [LICENSE](LICENSE) e [NOTICE.md](NOTICE.md).

Você pode reutilizar e adaptar as instruções para agentes em [`.agents/skills/`](.agents/skills/README.md). Mantenha o campo `license`, o aviso de direitos autorais e qualquer entrada `metadata.source` que identifique o projeto de origem. Agradecemos a referência a este repositório e ao commit usado. As condições completas estão no catálogo.
