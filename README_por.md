<!-- =============================================================================
ARMOR-IOS-CONTROL
Copyright (C) JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/ARMOR_BANNER.svg" alt="ARMOR-IOS-CONTROL banner" width="100%">
</p>

# 📱 ARMOR-IOS-CONTROL

<p align="center">
  <a href="README.md">🇺🇸 English</a> |
  <a href="README_spa.md">🇪🇸 Español</a> |
  <a href="README_fra.md">🇫🇷 Français</a> |
  <a href="README_ita.md">🇮🇹 Italiano</a> |
  <a href="README_deu.md">🇩🇪 Deutsch</a> |
  <a href="README_zho.md">🇨🇳 简体中文</a> |
  <a href="README_jpn.md">🇯🇵 日本語</a> |
  🇵🇹 <b>Português</b>
</p>

### Cliente de operador para iPhone do ARMOR-SERVER: estado, armar, alarmes, centrais de alarme, câmaras e o assistente, em oito idiomas

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 or later">
  <img src="https://img.shields.io/badge/Language-Swift-f05138.svg" alt="Language">
  <img src="https://img.shields.io/badge/UI-SwiftUI-0a84ff.svg" alt="UI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Languages">
  <img src="https://img.shields.io/badge/Tests-731%20passing-2ea44f.svg" alt="Tests">
  <img src="https://img.shields.io/badge/Version-0.1.9-0f6cbd.svg" alt="Version">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturity">
</p>

---

**Verificação de honestidade - o que funciona hoje:** as regras da app (ligação ao servidor, leitura das respostas, escolha do endereço, bloqueio do telemóvel, cofre da sessão, confiança no certificado, política de alarmes, casos de uso, corte do MJPEG) são o pacote Swift `ArmorCore`, coberto por 731 testes unitários que correm com `swift test` em macOS ou Linux, e `tools/ios_lint.py` verifica a estrutura, as oito tabelas de idiomas e o contrato sem Mac. O que **ainda não** está provado: os ecrãs SwiftUI e as partes que precisam de um iPhone (Face ID, porta-chaves, regras de certificado, câmara em direto, push com Firebase) não foram compilados no Xcode nem executados num dispositivo. A aplicação também corre de ponta a ponta contra um servidor simulado e um relógio simulado, incluindo cortes e falhas (evidência: simulador).

---

## 📋 Num relance

| | |
|---|---|
| Versão | `0.1.9` |
| Maturidade | Estrutura inicial |
| Função | Cliente de operador para iPhone do ARMOR-SERVER (família: Clients, pai: ARMOR-SERVER) |
| Tecnologia | Swift 5.9+ / SwiftUI, iOS 16+ |
| Testes | 731 (`swift test`) |
| Línguas | 8 (1793 frases por língua, verificadas pelo `ios_lint.py`) |
| Funciona em | Um iPhone com iOS 16+; os testes correm em macOS ou Linux |
| Em hardware real | Ainda não foi executado num iPhone nem num Apple Watch; as regras são testadas em Linux e a aplicação corre contra um servidor e um relógio simulados |
| Simulação | Um servidor simulado (`SimulatedServer`) e um relógio simulado (`SimulatedWatch`) permitem correr a aplicação de ponta a ponta sem hardware; os testes de cenário usam o controlador real |
| Licença | GPL-3.0-or-later |

**Ir para:** [Visão geral](#-visão-geral) · [Arquitetura](#-arquitetura) · [Segurança](#-segurança-e-proteção) · [Interfaces](#-interfaces) · [Configuração](#-configuração) · [Início rápido](#-início-rápido) · [Testes](#-testes) · [Problemas](#-resolução-de-problemas) · [Estrutura](#-estrutura-do-repositório) · [Relacionados](#-projetos-relacionados)

## 🚦 Estado do projeto

Cada linha é uma parte deste repositório e a luz diz até onde chega hoje. É escrita com o que o repositório consegue demonstrar (testes, compilações, execuções), não com o que está previsto.

🟢 Feito e verificado · 🟡 Funciona, com limites conhecidos · 🟠 Feito a meio ou ainda por verificar · 🔴 Por fazer ou a não funcionar

| Área | Estado | O que significa aqui |
|---|---|---|
| Software | 🟡 | As regras da app são um pacote Swift (`ArmorCore`) e a app SwiftUI é compilada para o simulador pela CI no macOS; não funcionou num iPhone. |
| Testes | 🟡 | Passam 731 testes unitários com `swift test` em macOS ou Linux, e o `tools/ios_lint.py` verifica a estrutura, as tabelas dos oito idiomas e o contrato sem um Mac; nenhum teste corre num dispositivo. |
| Interface | 🟠 | Os ecrãs SwiftUI são compilados para o simulador pela CI no macOS, mas não foram executados num iPhone. |
| Hardware | 🟠 | Não correu num iPhone nem num Apple Watch; a aplicação corre de ponta a ponta contra um servidor simulado e um relógio simulado, incluindo cortes e falhas (evidência: simulador), e o teste num iPhone e num relógio reais continua pendente. |
| Segurança | 🟠 | O bloqueio do telefone, o cofre da sessão e a confiança no certificado são regras testadas em Linux; o Face ID, o porta-chaves e as regras do certificado não correram num dispositivo. |
| Integração | 🟠 | A câmara em direto e o push através do Firebase não foram experimentados; a ligação ao servidor e a análise são testadas contra o contrato partilhado. |
| Documentação | 🟡 | Oito idiomas e o registo de alterações estão atualizados. |

## 🎯 Visão geral

* **Inicie sessão com o acesso do próprio servidor:** os endereços da casa (em casa e fora), utilizador e palavra-passe; a palavra-passe cria uma sessão HttpOnly e o telemóvel nunca a guarda; com **Lembrar-me** só fica guardado o nome de utilizador (na porta-chaves deste telemóvel, sem cópia de segurança). O papel **viewer** só olha: todo o botão que altera algo fica desligado.
* **Dois endereços:** o privado na Wi-Fi de casa e o de fora (um nome DNS dinâmico ou a VPN) com dados móveis; se um não responder tenta-se o outro e a mensagem diz o que falha.
* **Bloqueio com o telemóvel:** Face ID, Touch ID ou o código antes de armar, desarmar, silenciar uma sirene, desbloquear e as outras ordens críticas (ativo por defeito só com Face ID ou Touch ID) e, se o ativares, para abrir a app. O administrador pode exigi-lo, nunca baixar o que escolheste; um telemóvel sem código nunca fica de fora e o ecrã de bloqueio oferece sempre entrar com a palavra-passe. Opcionalmente (desligado, com aviso) a sessão guardada só se lê com o telemóvel desbloqueado.
* **Armar e desarmar** depois de verificar o que ficaria cego ou ruidoso, com o PIN para desarmar; **alarmes** a confirmar, com contador; as **centrais de alarme** (armar ausente ou em casa, desarmar, silenciar a sirene) e o **histórico**; **dispositivos** com Ligar / Desligar e confirmação para circuitos e críticos.
* **O detalhe de um alarme:** tal como na app Android: o botão Detalhes de um alarme abre uma folha com a gravidade, a origem, a hora e o estado e todos os factos que traz com a sua etiqueta na língua da app (a tabela é a do contrato, lida na biblioteca do núcleo); um facto que a tabela não conhece é mostrado tal como chega.
* **Câmaras** através do servidor (a app nunca tem a palavra-passe da câmara): uma grelha onde só correm as imagens visíveis, uma vista completa com cruzeta para mover a câmara e foto, e um fluxo pedido de novo com esperas crescentes se se cortar.
* **Avisos à tua medida:** silenciar tudo ou mostrá-lo sem som; desligar gravidades e tipos (um alarme crítico nunca é escondido, a não ser com o interruptor que silencia tudo); um ficheiro de som teu para cada gravidade e cada tipo, com botão de reprodução; e a voz que diz os alarmes (mulher, homem, idade, estilo, velocidade, avisos de baixa gravidade), com botão de teste. Uma câmara com duas lentes numa só imagem aparece como duas janelas. Os avisos também aparecem com a app aberta (um banner e o som do aviso); o que escolheu sobre ocultar ou silenciar um aviso continua a ter prioridade.
* **O assistente:** ordens escritas (o microfone do teclado dita) e, só se a ativar nas definições (desligada por predefinição), uma ordem falada com o seu próprio botão, com uma confirmação ligada a ti para armar e desarmar, atrás do bloqueio.
* **Confiança no certificado:** a chave do certificado da instalação é memorizada na primeira vez ou emparelhada com o QR do Studio; se mudar, a ligação é recusada e é avisado.
* **Oito idiomas** (inglês, espanhol, alemão, francês, italiano, japonês, chinês e português de Portugal), a escolher em *Mais > Idioma* ou a seguir o telemóvel, com ajuda para cada ecrã.
* **Configurar um nó de campo por Bluetooth e o seu código de emparelhamento:** Mais > Configurar um nó encontra os nós que se anunciam, entra com um utilizador do nó ou cria o seu administrador com o código de configuração, e define o nome, o Wi-Fi, o endereço, o broker e o modo Bluetooth; depois volta a procurar o nó e diz se entrou na rede ou porque não entrou. Mostra o código QR de um nó (o nome e o endereço do servidor, sem segredos) e lê um com a câmara. Segue a app Android; as regras estão testadas, o rádio e a câmara não foram experimentados num iPhone.
* **A saúde dos nós:** Mais > Saúde dos nós (operadores e administradores) mostra o que cada nó comunica (tempo ligado, porque reiniciou, memória, ligação, último erro) e os avisos levantados pelo servidor, com os nós a ver primeiro.
* **Controlo dos nós (administradores):** Mais > Controlo dos nós reinicia, pausa, retoma, põe em espera, identifica, pede um diagnóstico ou liga e termina a manutenção de um nó ou de todos; as ordens delicadas pedem para voltar a escrever o nome do nó, e a linha de cada nó mostra até onde chegou. Nada apaga definições ou credenciais nem desliga um nó.
* **O configurador de um nó, dentro da app:** Mais > Configurar nós abre a página própria do nó (pelo seu endereço na rede de casa, ou através do servidor a partir de qualquer lado), limitada a esse nó. Guardar um ficheiro a partir da página (a exportação das definições) ainda não foi portado. Quando o servidor serve os painéis dos nós a partir de uma origem própria, a app pede-lhe um bilhete de utilização única e abre o painel aí, confirmando a identidade se o servidor o exigir.
* **Os dispositivos que se ligam e o plano do radar:** *Alarmes > Ligações* lista os dispositivos e apps que o servidor viu; *Mais > Radar* desenha o local como o Studio o desenhou, em 2D, com as pessoas que os radares seguem (a vista 3D da app Android ainda não foi portada).
* **Presença e uma fotografia no aviso (ambas desligadas até escolheres):** um interruptor deixa o telemóvel dizer ao servidor apenas a palavra *em casa* ou *fora* ao atravessar o círculo do lembrete ao sair (o local nunca sai do telemóvel; o servidor precisa de ter ligada a sua opção «Presença por pessoa»); outra junta ao aviso de uma câmara que deixou de responder a sua fotografia, pedida ao seu próprio servidor e nunca através de um serviço de push.
* **Ocultar o texto dos avisos (desligado até escolheres):** o aviso diz apenas que há um novo, mesmo com o telemóvel desbloqueado; o texto e a fotografia veem-se ao abrir a app. A voz dos alarmes diz então apenas que há um novo aviso. Para os push que chegam com a app fechada é uma extensão de serviço de notificações que o faz, e precisa de uma assinatura com o grupo de apps. Não experimentado num iPhone.
* **Atualizar o equipamento a partir do telemóvel (administradores):** Mais > Atualizar o equipamento mostra se o servidor e o ajudante o permitem (desligado por predefinição: com o interruptor desligado não oferece nada), lista os programas que se podem atualizar, mostra uma pré-visualização com a versão instalada e a publicada e um plano de uso único com contagem decrescente, e aplica-o depois de escrever o nome do projeto, com a sua prova de identidade e o código de uso único do administrador; os passos e o registo do trabalho acompanham-se em direto e cada recusa do servidor é dita em palavras simples.
* **Modos de armar do servidor (Ausente, Em casa, Noite):** quando o servidor tem os modos de armar ativados (Studio, Configuração > Segurança), o botão de armar do ecrã de estado abre um seletor para armar num modo, mudar de um para outro ou desarmar; um modo sem nada atribuído pede confirmação, uma mudança para um modo que defende menos pede o PIN como desarmar, e o estado mostra o modo em vigor. Armar a partir de desarmado executa primeiro a verificação antes de armar, como um armar normal. Com os modos desligados a app arma e desarma como antes. Segue a app Android; o código e os seus testes estão escritos e não foram compilados nem experimentados num iPhone.
* **Solar, baterias e rede elétrica, para administradores e operadores:** Mais > Solar mostra os totais (sol, consumo, estado de carga, rede) e cada inversor e bateria com os seus valores, células, contadores e registo de eventos; Mais > Elétrica mostra a entrada de rede, os circuitos e os barramentos de corrente contínua com os comutadores; Mais > Manutenção de baterias (só administradores) oferece as operações simples numa bateria Pylontech em dois passos (o nó verifica, o ecrã mostra exatamente o que será feito, e só se escreve depois de voltar a escrever o número de série). Os ecrãs voltam a perguntar a cada poucos segundos, num ritmo guardado num ficheiro de configuração. Segue a app Android; o código e os seus testes estão escritos e não foram compilados nem experimentados num iPhone. Cada módulo de bateria mostra o seu estado em ícone, palavra e cor e todas as suas células (tensão e barra), com um piscar suave nas falhas que fica parado com Reduzir movimento.
* **Tempo, rede, procura de nós, serviços e segurança:** Mais > Meteorologia mostra o tempo de um lugar que escolhe (agora, a chuva da próxima hora, 48 horas, dez dias, ar, pólen, sol e lua) com um radar de chuva e nuvens em direto; só sai do telemóvel a coordenada do lugar e o servidor não intervém. Mais > Rede mostra a internet, os dispositivos, os cortes e o que mudou; os ecrãs Solar e Elétrica têm um painel que procura nós na rede. Mais > Serviços lista os programas e os nós de campo, ativos ou não. Mais > Segurança gere o segundo fator da conta, as sessões abertas e como o servidor vê o telemóvel (para administradores também a VPN da casa e o endereço dinâmico; a chave privada de um dispositivo mostra-se uma vez, nunca fica guardada e copiá-la está desativado, salvo se as definições o permitirem). Um alarme solar, de bateria ou elétrico abre o seu ecrã a partir do detalhe. Segue a app Android; o código e os seus testes estão escritos e não foram compilados nem experimentados num iPhone.
* **Todo o sistema no ecrã de estado e uma janela para os alarmes:** o ecrã de estado conta os nós de todos os tipos (radar, solar, elétrico, central de alarme, painel de parede), e não só os nós de radar do fluxo em direto, e um toque abre a sua saúde; enquanto um alarme espera por uma pessoa, um aviso pulsa sobre todos os ecrãs exceto os alarmes (vermelho e rápido se for crítico, âmbar nos restantes, parado se o telemóvel estiver definido para menos movimento), diz qual é o pior alarme e quantos esperam, e deixa abrir os alarmes, confirmar a partir do aviso ou fechá-lo até chegar outro alarme. O telemóvel também diz ao servidor o idioma da app ao registar-se para o push, para que o aviso chegue escrito nele. Segue a app Android; o código e os seus testes estão escritos e não foram experimentados num iPhone.
* **Abrir a câmara a partir de um aviso, e um widget a caminho:** um aviso sobre uma câmara (uma que deixou de responder, ou um alarme levantado por uma câmara) traz a ação "Abrir câmara"; ao tocar, a app passa ao separador Câmaras com essa câmara em ecrã inteiro. O que diz um widget do ecrã inicial (armado, desarmado ou sem dados) está pronto no núcleo nos oito idiomas, e o seu código espera em `docs/widget` até um Mac o construir como alvo; tal como o atalho da app Android, só mostra e abre a app, nunca arma nem desarma. Segue a app Android; o código e os seus testes estão escritos e não foram experimentados num iPhone.
* **Um telemóvel de confiança, desligado até o ligares:** quando o administrador o permite no Studio, um interruptor em Mais > Bloqueio com o telemóvel faz o telemóvel criar um par de chaves dentro do Secure Enclave (não pode ser exportada e só funciona com o telemóvel desbloqueado), registar a metade pública no servidor e renovar a sessão assinando um desafio de utilização única em vez de pedir de novo a palavra-passe e o código. Um telemóvel que o servidor já não conhece esquece o seu id, um telemóvel bloqueado tenta mais tarde, e desligar o interruptor ou terminar a sessão faz o servidor esquecer o telemóvel. Segue a app Android; as regras são testadas com um servidor falso e uma chave falsa, e o próprio Secure Enclave não foi experimentado num iPhone.
* **Os alarmes num Apple Watch, desligados por defeito:** um interruptor nas definições da voz dos alarmes envia os avisos que verias (só o título e o texto, nunca um que tenhas escolhido ocultar) para um relógio emparelhado que corre a app do Apple Watch do ARMOR-WATCH, o qual pode confirmar um alarme com um toque; o telemóvel só age sobre essa confirmação para um alerta que acabou de enviar, uma vez e com a sua própria sessão. As mensagens são as do contrato do ARMOR-WATCH, as mesmas que a app Android envia a um relógio Wear OS, e são testadas num Mac na CI; a app do Apple Watch segue dentro desta app (o projeto do Xcode incorpora-a e a CI compila as duas para o simulador) e nada correu com um relógio real.
* **Gráficos solares que se recolhem:** o ecrã Solar desenha o histórico que o ARMOR-SERVER guarda do banco completo, de cada pack, de cada bateria e das suas células e de cada inversor, de 1 hora a 30 dias, em secções que o telemóvel memoriza. Compilado e testado apenas pela CI; não foi executado num iPhone.
* **Modo de manutenção de baterias (administradores e operadores; ainda por compilar: à espera de um Mac):** Mais > Modo de manutenção de baterias põe um grupo em serviço enquanto um módulo é retirado por um tempo, para sempre, substituído, acrescentado ou movido para outro grupo ou nó, para que um grupo que deixa de reportar não seja tomado por avariado. Abres uma sessão (o módulo da lista ou pela sua etiqueta, lida com a câmara), segues as fases, lês os avisos antes do primeiro passo, respondes às perguntas do nó e só registas uma bateria nova lendo a sua etiqueta (nunca escrita à mão, e nunca duas vezes: uma série que está noutro sítio é recusada). Uma bateria que se move são duas sessões ligadas, e uma que fica a caminho é listada e avisada no topo. Uma bateria sem série legível recebe uma chave que inventas, que começa por `SYN-`. O Apple Watch é avisado de cada evento e o ecrã lembra-te de hora a hora quando o tempo passa (nunca um alarme). Nunca se envia nada a uma bateria.

## 🧩 Papel no A.R.M.O.R.

O ARMOR-IOS-CONTROL é a janela do iPhone para o mesmo [ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER) que o [ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO) e o [ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL) usam: lê e ordena através dele e nada mais, e fala o mesmo contrato que a app Android.

| Nome | Como | Para quê |
|---|---|---|
| ARMOR-SERVER | HTTP `/api/v1`, MJPEG | Tudo o que a app lê e ordena; não fala com mais nada |
| ARMOR-ANDROID-CONTROL | mesmo contrato | O `ios_lint.py` verifica que a app só chama caminhos que o cliente Android também chama |
| ARMOR-STUDIO | QR | Emparelha a chave do certificado da instalação |

## 🏛️ Arquitetura

<p align="center">
  <img src="images/architecture.svg" alt="Arquitetura de ARMOR-IOS-CONTROL: quem o chama, o que contém e de que depende" width="100%">
</p>

## 🔒 Segurança e proteção

| Ameaça | Defesa |
|---|---|
| A palavra-passe no telemóvel | Nunca guardada: *Lembrar-me* guarda só o nome de utilizador, no Keychain deste telemóvel e nunca em cópias de segurança; a sessão é um cookie HttpOnly do servidor |
| Uma ordem crítica com o telemóvel noutras mãos | Face ID, Touch ID ou o código antes de armar, desarmar, silenciar uma sirene, desbloquear e as outras ordens críticas; o administrador pode exigi-lo, nunca baixar o que escolheste; um telemóvel sem código nunca fica de fora |
| Um certificado alterado ou forjado | A chave do certificado da instalação é memorizada à primeira vez ou emparelhada com o QR do Studio; se mudar, a ligação é recusada e é avisado |
| A palavra-passe enviada em claro | HTTP simples só para um endereço de rede privada ou loopback (`NSAllowsLocalNetworking`); tudo o resto exige https, senão a app recusa enviar a palavra-passe |
| Uma palavra-passe de câmara no telemóvel | As câmaras passam pelo servidor: a app não tem palavra-passe de câmara nem endereço RTSP |
| Um visualizador altera algo | O papel *visualizador* só vê: todos os botões que alteram algo estão desligados; o servidor volta a verificar |
| O assistente arma ou desarma por engano | Ordens escritas (o microfone do teclado dita) ou ordem falada só se a ativar (desligada por predefinição); armar e desarmar exigem uma confirmação ligada a si, atrás do bloqueio do telemóvel |

Os textos de permissões (Face ID, rede local, Bluetooth, câmara, microfone e localização, incluindo "sempre") existem nas oito línguas. A localização só é pedida para o lembrete ao sair de casa; não sai do telefone, exceto a palavra em casa ou fora se ativar a partilha da sua presença. Nada disto correu num iPhone: o Face ID, o Keychain e as regras de certificado não foram testados num dispositivo. Leia [docs/CLIENT_BOUNDARY.md](docs/CLIENT_BOUNDARY.md) e [SECURITY.md](SECURITY.md).

## 🔌 Interfaces

É um cliente: chama 86 caminhos do ARMOR-SERVER (o `tools/ios_lint.py` conta-os e verifica que o cliente Android também os chama) e corta o fluxo MJPEG das câmaras com um analisador próprio (`MjpegParser.swift`).

| Parte | O que define |
|---|---|
| Dois endereços | O privado no Wi-Fi de casa e o de fora (um nome DNS dinâmico ou a VPN) com dados móveis; se um não responder tenta-se o outro e a mensagem diz o que falhou (`Reach.swift`, `Connector.swift`) |
| Câmaras | Uma grelha onde só correm as imagens visíveis, uma vista completa com comando para mover a câmara e um instantâneo, e um fluxo pedido de novo com esperas crescentes se cair |
| Push | Os alarmes só chegam a uma app fechada por push (`Push.swift`, Firebase), e só se o servidor tiver o push ativo e a instalação trouxer o seu próprio `GoogleService-Info.plist`; não experimentado |

## ⚙️ Configuração

| Nome | Valor | O que define |
|---|---|---|
| iOS | 16.0+ | Versão mínima, definida em `project.yml` |
| Xcode / Swift | 15+ / 5.9+ | Para compilar a app / para executar os testes |
| `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` | 0.1.9, 13 | A versão da app, de `project.yml` |
| `GoogleService-Info.plist` | para push | O ficheiro próprio da instalação, nunca guardado no repositório |
| `pins_strict_chain` | on | Exigir também que a cadeia do servidor leve ao mesmo certificado guardado no emparelhamento (assinado elo a elo); um emparelhamento anterior continua válido, com um aviso. Um interruptor do painel de emparelhamento de certificados desliga-o |
| `scheme_memory` | ligado | Nada é enviado por http sem cifra a um anfitrião que já respondeu por https; esquecido quando o endereço muda nas definições ou os certificados guardados são esquecidos |

Na app: os dois endereços, *Lembrar-me*, o bloqueio do telemóvel e a língua (as oito ou seguir o telemóvel) em *Mais > Língua*.

## 🚀 Início rápido

**Requisitos:** um Mac com Xcode 15+ e iOS 16+ para compilar a app; Swift 5.9+ (macOS ou Linux) para os testes; Python 3.11 para as verificações.

```sh
swift test                  # 731 tests of ArmorCore (macOS or Linux)
python tools/ios_lint.py    # structure, eight languages, contract (any system)
xcodegen generate           # then open ARMOR-IOS-CONTROL.xcodeproj in Xcode (on a Mac)
```

O projeto Xcode gera-se a partir de `project.yml` com o XcodeGen. Escolhe uma equipa de assinatura, adiciona o ícone da app e, para o push, o `GoogleService-Info.plist` da instalação (nunca guardado no repositório). Vê o [limite do cliente](docs/CLIENT_BOUNDARY.md).

**Um iPhone sem conta Apple Developer:** o workflow manual *iOS unsigned build* (Actions > Run workflow) compila a app para o simulador e empacota um IPA sem assinatura; os dois ficam como artefactos, com o seu SHA-256 no resumo da execução. Descarrega o IPA, verifica a sua soma de verificação e assina-o tu com o teu Apple ID no AltStore ou no Sideloadly (My Apps > + > o IPA): a assinatura dura 7 dias e renova-se a partir da mesma ferramenta, e as notificações push não funcionam numa compilação assinada assim. Nada disto foi executado num iPhone real.

## 🧪 Testes

```sh
swift test                  # macOS or Linux
python tools/ios_lint.py    # any system, no Mac needed
python -I tools/armor_ci_validate.py
```

| Ficheiro de testes | Testes | O que cobre |
|---|---|---|
| `ControllerTests.swift` | 15 | Os casos de uso do controlador |
| `ClientTests.swift` | 15 | A ligação ao servidor e a sua interpretação |
| `LockTests.swift` | 12 | O bloqueio do telemóvel |
| `ModelsTests.swift` | 12 | Os modelos lidos do servidor |
| `ReachTests.swift` | 11 | A escolha entre os dois endereços |
| `SecurityTests.swift` | 8 | O cofre da sessão e a confiança no certificado |
| `EndpointTests.swift`, `MjpegTests.swift`, `TranslatorTests.swift` | 7 + 10 + 7 | A leitura de endereços, o corte MJPEG e o tradutor |
| `ResponseLimitTests.swift` | 2 | A resposta mais longa que a app aceita de um servidor |
| `SimulationScenarioTests.swift` | 18 | A app de ponta a ponta contra um servidor simulado e um relógio simulado: acesso, armação, alarmes, um alarme confirmado no relógio, cortes e recusas |
| `OpenCameraTests.swift`, `TrustedPhoneTests.swift`, `AlarmBannerTests.swift` | 8 + 18 + 10 | A ação de câmara de um aviso, o telemóvel de confiança (as suas regras, com um servidor falso e uma chave falsa) e a janela de alarme |
| `ElevationFormTests.swift`, `QrImageTests.swift` | 3 + 5 | A folha da nova prova de identidade e o código QR de emparelhamento desenhado e lido como imagem (os 5 do QR precisam de um Mac) |
| `NodeBleTests.swift`, `NodeHealthTests.swift` | 17 + 5 | O canal Bluetooth de um nó (tramas, pedidos, código de configuração, definições, SHA-256) e a saúde dos nós |
| `SessionAndScreensTests.swift` | 14 | Os ecrãs não afirmam nada por ler: estado e permissões lidos um a um, alarmes atrasados ainda em curso, passagem entre os dois endereços, fila do relógio, botões das notificações |
| `NodeControlTests.swift`, `ConnectionsTests.swift`, `NodePanelTests.swift`, `SiteDesignTests.swift` | 8 + 2 + 6 + 11 | O controlo dos nós, as ligações, o endereço da página de um nó e o plano do radar |
| `PolicyTests.swift`, `AlarmCodesTests.swift`, `AlarmFactsTests.swift` | 6 + 4 + 7 | A política de alarmes e os códigos de alarme |
| `SolarTests.swift`, `BatteryTests.swift`, `ElectricalTests.swift`, `ScreenPollingTests.swift`, `EquipmentClientTests.swift`, `AlarmRouteTests.swift`, `NetworkTests.swift`, `WeatherTests.swift`, `ServicesSecurityTests.swift` | 14 + 10 + 5 + 3 + 10 + 2 + 9 + 11 + 8 | Solar, baterias, rede elétrica e as chamadas do cliente |

Os 731 testes usam dados de um servidor real. O `tools/ios_lint.py` passa sem Mac: 133 ficheiros Swift, 1793 frases em 8 línguas, 86 caminhos do servidor. Nenhum teste corre num dispositivo.

## 🏗️ Compilação e publicação

O projeto Xcode gera-se a partir de `project.yml` com o XcodeGen: escolhe uma equipa de assinatura, junta o ícone da app a `App/Resources/Assets.xcassets/AppIcon.appiconset` e, para push, o `GoogleService-Info.plist` da instalação. Nunca foi compilado no Xcode.

## 🩺 Resolução de problemas

| Vê | Porque | Faça |
|---|---|---|
| A ligação é recusada e és avisado | A chave do certificado da instalação mudou | Emparelha de novo com o QR do Studio se o mudaste de propósito |
| Nenhum dos dois endereços responde | Endereço errado, sem rede, ou http para um sítio fora de casa (recusado: a palavra-passe não é enviada em claro) | Verifica os dois endereços; usa https fora de casa |
| `wrong_pin`, `pin_locked`, `pin_not_set` | O servidor recusa o PIN de desarmar; a app mostra o código na tua língua | Escreve o PIN de novo ou espera o fim do bloqueio; define-o no Studio |

## 📂 Estrutura do repositório

<p align="center">
  <img src="images/repository-structure.svg" alt="Estrutura do repositório de ARMOR-IOS-CONTROL" width="100%">
</p>

<details>
<summary>Versão em texto da árvore</summary>

```text
ARMOR-IOS-CONTROL/
├── Sources/ArmorCore/                   as regras da app: um pacote Swift
├── App/                                 os ecrãs SwiftUI e as partes que precisam de um iPhone
├── Tests/                               731 testes e dados de um servidor real
├── docs/                                os guias deste repositório
├── tools/                               as verificações de CI partilhadas e as ferramentas do projeto
├── .github/                             fluxo de CI e modelos de issues e pull requests
├── images/                              faixa, ícone e as duas imagens deste README
├── NoticeService/                       o serviço que oculta o texto de um push quando pedido
├── Radar/                               a página do radar do ecrã do tempo
├── armor.project.json                   manifesto: versão, função, maturidade, comando de build
├── CHANGELOG.md                         o que mudou em cada versão
├── SECURITY.md SUPPORT.md LICENSE       política de segurança, apoio e licença
├── CONTRIBUTING.md CODE_OF_CONDUCT.md   como contribuir e o código de conduta
├── Package.swift                        o pacote Swift: ArmorCore e os seus testes
├── project.yml                          XcodeGen: daqui gera-se o projeto Xcode
└── .gitattributes .gitignore            definições do Git
```

</details>

## 🗺️ Roteiro e limites conhecidos

**Limites conhecidos hoje**

* Nada correu num iPhone: os ecrãs SwiftUI não foram compilados no Xcode; o Face ID, o Keychain, as regras de certificado, a câmara em direto, os sons dos avisos, a voz e o push via Firebase não foram testados.
* Só as regras (`ArmorCore`) estão testadas, e só em Linux.
* A app não vigia em segundo plano: o iOS não deixa uma app fechada consultar o servidor.

**A seguir**

* Compilar os ecrãs no Xcode e correr a app num iPhone contra a bancada de testes CM5.
* Experimentar o Face ID, o Keychain, as regras de certificado, a câmara em direto e o push.

## 🌍 Idiomas

O README e os textos existem em inglês, espanhol, francês, italiano, alemão, chinês, japonês e português europeu.

## 🔗 Projetos relacionados

O **A.R.M.O.R.** (Autonomous Radar & Multimodal Observation Range) é um sistema de segurança perimetral feito de repositórios independentes. Cada um tem a sua própria versão, os seus próprios testes e o seu próprio README; esta é a família:

* **[ARMOR-COMMON](https://github.com/JuanenRac/ARMOR-COMMON)** - Contratos de mensagens, validadores, vetores de conformidade e tipos gerados
* **[ARMOR-NODE-RADAR](https://github.com/JuanenRac/ARMOR-NODE-RADAR)** - Firmware de nó de campo para ESP32-S3 com três radares e o seu próprio painel web
* **[ARMOR-NODE-SOLAR](https://github.com/JuanenRac/ARMOR-NODE-SOLAR)** - Protocolos de inversores e baterias solares e as mensagens de um nó porta de ligação
* **[ARMOR-NODE-ELECTRICAL](https://github.com/JuanenRac/ARMOR-NODE-ELECTRICAL)** - Nó elétrico: contadores, a mensagem das leituras da rede e as regras de comutação
* **[ARMOR-NODE-ALARM](https://github.com/JuanenRac/ARMOR-NODE-ALARM)** - Nó e painel de alarme: zonas, armar, atrasos, sirene e PIN, com o servidor ou sem ele
* **[ARMOR-NODE-HMI](https://github.com/JuanenRac/ARMOR-NODE-HMI)** - Painel tátil: o estado do sistema num ecrã de parede, armar e reconhecer, e a casa do assistente de voz
* **[ARMOR-NODE-SOLAR-HMI](https://github.com/JuanenRac/ARMOR-NODE-SOLAR-HMI)** - Ecrã tátil solar: as baterias e os inversores tal como o ARMOR-SERVER os conhece (funciona na sua placa real)
* **[ARMOR-NETWORK](https://github.com/JuanenRac/ARMOR-NETWORK)** - A rede local: os seus dispositivos, a internet e o que muda
* **[ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER)** - Coordenador central: telemetria, alarmes, dispositivos, leituras solares e câmaras
* **[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO)** - Consola web: câmaras, radar, alarmes, energia solar e o desenhador 2D/3D do local
* **[ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL)** - Cliente de operador Android com radar 2D/3D em direto
* **ARMOR-IOS-CONTROL** (este repositório) - Cliente de operador para iPhone
* **[ARMOR-WATCH](https://github.com/JuanenRac/ARMOR-WATCH)** - Cliente de relógio mínimo: avisos de alarme e confirmação de alarme
* **[ARMOR-SERVER-AI](https://github.com/JuanenRac/ARMOR-SERVER-AI)** - Política de inferência visual que explica as suas decisões e nunca atua
* **[ARMOR-VISION](https://github.com/JuanenRac/ARMOR-VISION)** - Zonas de câmara, máscaras e regras de deteção para o Jetson Orin NX
* **[ARMOR-VOICE-AI](https://github.com/JuanenRac/ARMOR-VOICE-AI)** - Intenções de voz offline com uma confirmação que não pode ser falsificada
* **[ARMOR-HARDWARE](https://github.com/JuanenRac/ARMOR-HARDWARE)** - Caixas, eletrónica e a matriz de aceitação em bancada
* **[ARMOR-DEVOPS](https://github.com/JuanenRac/ARMOR-DEVOPS)** - Implantação, a bancada de testes do CM5, cópias de segurança e TLS
* **[ARMOR-SIMULATOR](https://github.com/JuanenRac/ARMOR-SIMULATOR)** - Simulador de telemetria offline com falhas repetíveis
* **[ARMOR-UPDATER](https://github.com/JuanenRac/ARMOR-UPDATER)** - Deteta, instala e atualiza os repositórios do próprio ecossistema
* **[ARMOR-DOCS](https://github.com/JuanenRac/ARMOR-DOCS)** - Arquitetura, base de segurança e a matriz de capacidades

## 📚 Documentação

* [Limites do cliente](docs/CLIENT_BOUNDARY.md): o que o cliente faz e nunca faz, e como o compilar
* [Matriz de capacidades: o que está demonstrado e o que não está](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/CAPABILITY_MATRIX.md)
* [Catálogo de projetos: versões e como os repositórios dependem uns dos outros](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/PROJECT_CATALOG.md)
* [Registo de alterações deste repositório](CHANGELOG.md)

## 🤝 Contribuir e comunidade

* Antes de um pull request, execute `swift test` and `python tools/ios_lint.py` and `python -I tools/armor_ci_validate.py`: tem de passar. Consulte [CONTRIBUTING.md](CONTRIBUTING.md) e o [código de conduta](CODE_OF_CONDUCT.md).
* O README existe em oito idiomas e é gerado a partir das fontes do ARMOR-DOCS: uma alteração ao texto faz-se lá.
* Uma alteração a uma mensagem entre componentes começa no ARMOR-COMMON.
* Não descreva como a funcionar numa placa aquilo que só foi compilado.
* Comunique uma vulnerabilidade em privado: [SECURITY.md](SECURITY.md). Perguntas, ideias e relatórios: electrohobby3d@gmail.com ([SUPPORT.md](SUPPORT.md)).

## 👤 AUTOR

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 LICENÇA

GPL-3.0-or-later - consulte [LICENSE](LICENSE).
