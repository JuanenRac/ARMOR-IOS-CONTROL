<!-- =============================================================================
ARMOR-IOS-CONTROL
Copyright (C) JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/ARMOR_BANNER.svg" alt="Bannière d'ARMOR-IOS-CONTROL" width="100%">
</p>

# 📱 ARMOR-IOS-CONTROL

<p align="center">
  <a href="README.md">🇺🇸 English</a> |
  <a href="README_spa.md">🇪🇸 Español</a> |
  🇫🇷 <b>Français</b> |
  <a href="README_ita.md">🇮🇹 Italiano</a> |
  <a href="README_deu.md">🇩🇪 Deutsch</a> |
  <a href="README_zho.md">🇨🇳 简体中文</a> |
  <a href="README_jpn.md">🇯🇵 日本語</a> |
  <a href="README_por.md">🇵🇹 Português</a>
</p>

### Client opérateur iPhone d'ARMOR-SERVER : état, armement, alarmes, centrales d'alarme, caméras et assistant, en huit langues

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 ou ultérieure">
  <img src="https://img.shields.io/badge/Language-Swift-f05138.svg" alt="Langage">
  <img src="https://img.shields.io/badge/UI-SwiftUI-0a84ff.svg" alt="UI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Langues">
  <img src="https://img.shields.io/badge/Tests-731%20passing-2ea44f.svg" alt="Tests">
  <img src="https://img.shields.io/badge/Version-0.1.9-0f6cbd.svg" alt="Version">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Maturité">
</p>

---

**Vérification d'honnêteté - ce qui fonctionne aujourd'hui :** les règles de l'app (liaison au serveur, lecture des réponses, choix de l'adresse, verrou du téléphone, coffre de la session, confiance dans le certificat, politique d'alarmes, cas d'usage, découpage du MJPEG) forment le paquet Swift `ArmorCore`, couvert par 731 tests unitaires qui s'exécutent avec `swift test` sous macOS ou Linux, et `tools/ios_lint.py` vérifie la structure, les huit tables de langues et le contrat sans Mac. Ce qui n'est **pas** encore prouvé : les écrans SwiftUI et les parties qui exigent un iPhone (Face ID, trousseau, règles de certificat, caméra en direct, push via Firebase) n'ont pas été compilés dans Xcode ni exécutés sur un appareil. L'app fonctionne aussi de bout en bout face à un serveur simulé et une montre simulée, coupures et pannes comprises (preuve : simulateur).

---

## 📋 En un coup d'œil

| | |
|---|---|
| Version | `0.1.9` |
| Maturité | Ébauche |
| Rôle | Client opérateur iPhone pour ARMOR-SERVER (famille : Clients, parent : ARMOR-SERVER) |
| Technologie | Swift 5.9+ / SwiftUI, iOS 16+ |
| Tests | 731 (`swift test`) |
| Langues | 8 (1793 phrases par langue, vérifiées par `ios_lint.py`) |
| Fonctionne sur | Un iPhone avec iOS 16+ ; les tests tournent sous macOS ou Linux |
| Sur matériel réel | Pas encore exécuté sur un iPhone ni sur une Apple Watch ; les règles sont testées sous Linux et l'app fonctionne face à un serveur et une montre simulés |
| Simulation | Un serveur simulé (`SimulatedServer`) et une montre simulée (`SimulatedWatch`) font fonctionner l'app de bout en bout sans matériel ; des tests de scénarios pilotent le vrai contrôleur |
| Licence | GPL-3.0-or-later |

**Aller à :** [Présentation](#-présentation) · [Architecture](#-architecture) · [Sécurité](#-sécurité-et-protection) · [Interfaces](#-interfaces) · [Configuration](#-configuration) · [Démarrage rapide](#-démarrage-rapide) · [Tests](#-tests) · [Dépannage](#-dépannage) · [Structure](#-structure-du-dépôt) · [Liés](#-projets-liés)

## 🚦 État du projet

Chaque ligne est une partie de ce dépôt et le feu dit où elle en est aujourd'hui. Elle est écrite d'après ce que le dépôt peut montrer (tests, compilations, exécutions), pas d'après ce qui est prévu.

🟢 Fait et vérifié · 🟡 Fonctionne, avec des limites connues · 🟠 À moitié fait ou pas encore vérifié · 🔴 Pas fait ou ne fonctionne pas

| Domaine | État | Ce que cela veut dire ici |
|---|---|---|
| Logiciel | 🟡 | Les règles de l'application forment un paquet Swift (`ArmorCore`) et l'app SwiftUI est compilée pour le simulateur par la CI sous macOS ; elle n'a pas tourné sur un iPhone. |
| Tests | 🟡 | 731 tests unitaires réussissent avec `swift test` sous macOS ou Linux, et `tools/ios_lint.py` vérifie la structure, les tables des huit langues et le contrat sans Mac ; aucun test ne tourne sur un appareil. |
| Interface | 🟠 | Les écrans SwiftUI sont compilés pour le simulateur par la CI sous macOS mais n'ont pas été exécutés sur un iPhone. |
| Matériel | 🟠 | Elle n'a pas tourné sur un iPhone ni sur une Apple Watch ; l'app fonctionne de bout en bout face à un serveur simulé et une montre simulée, coupures et pannes comprises (preuve : simulateur), et l'essai sur un vrai iPhone et une vraie montre reste à faire. |
| Sécurité | 🟠 | Le verrouillage du téléphone, le coffre de la session et la confiance dans le certificat sont des règles testées sous Linux ; Face ID, le trousseau et les règles du certificat n'ont pas tourné sur un appareil. |
| Intégration | 🟠 | La caméra en direct et le push via Firebase n'ont pas été essayés ; la liaison au serveur et l'analyse sont testées contre le contrat partagé. |
| Documentation | 🟡 | Huit langues et le journal des modifications sont à jour. |

## 🎯 Présentation

* **Connexion avec l'identifiant du serveur lui-même :** les adresses de la maison (à la maison et à l'extérieur), utilisateur et mot de passe ; le mot de passe crée une session HttpOnly et n'est jamais conservé sur le téléphone ; avec **Se souvenir de moi**, seul le nom d'utilisateur est conservé (dans le trousseau de ce téléphone, jamais sauvegardé). Le rôle **viewer** regarde seulement : tout bouton qui modifie quelque chose est désactivé.
* **Deux adresses :** la privée sur le Wi-Fi de la maison, celle de l'extérieur (un nom DNS dynamique ou le VPN) avec les données mobiles ; si l'une ne répond pas, l'autre est essayée et le message dit ce qui échoue.
* **Verrou du téléphone :** Face ID, Touch ID ou le code avant d'armer, de désarmer, de couper une sirène, de déverrouiller et les autres ordres critiques (activé par défaut seulement avec Face ID ou Touch ID) et, si tu l'actives, pour ouvrir l'app. Ton administrateur peut l'exiger, jamais baisser ce que tu as choisi ; un téléphone sans code n'est jamais bloqué et l'écran verrouillé propose toujours de se connecter avec le mot de passe. En option (désactivé, avec avertissement), la session enregistrée n'est lisible que téléphone déverrouillé.
* **Armer et désarmer** après vérification de ce qui resterait aveugle ou bruyant, avec le PIN pour désarmer ; **alarmes** à acquitter, avec compteur ; les **centrales d'alarme** (armer absent ou présent, désarmer, couper la sirène) et l'**historique** ; **appareils** avec Marche / Arrêt et confirmation pour les circuits et les appareils critiques.
* **Le détail d'une alarme :** comme l'app Android : le bouton Détails d'une alarme ouvre une feuille avec sa gravité, sa source, son heure et son état, et tous les faits qu'elle porte avec leur libellé dans la langue de l'app (la table est celle du contrat, lue dans la bibliothèque cœur) ; un fait que la table ne connaît pas est montré tel qu'il arrive.
* **Caméras** via le serveur (l'app n'a jamais le mot de passe de la caméra) : une grille où seules les images à l'écran tournent, une vue complète avec une croix pour déplacer la caméra et une photo, et un flux redemandé avec des attentes croissantes s'il se coupe.
* **Des avis à ta mesure :** tout mettre en sourdine ou l'afficher sans son ; désactiver des gravités et des types (une alarme critique n'est jamais masquée, sauf par l'interrupteur qui coupe tout) ; un fichier de son à toi pour chaque gravité et chaque type, avec un bouton de lecture ; et la voix qui dit les alarmes (femme, homme, âge, style, vitesse, avis de faible gravité), avec un bouton d'essai. Une caméra à deux objectifs dans une même image apparaît comme deux fenêtres. Les notices s'affichent aussi quand l'app est ouverte (une bannière et le son de la notice) ; ce que tu as choisi pour masquer ou couper une notice passe toujours en premier.
* **L'assistant :** commandes écrites (le micro du clavier dicte) et, seulement si tu l'actives dans les réglages (désactivée par défaut), un ordre parlé avec son propre bouton, avec une confirmation liée à toi pour armer et désarmer, derrière le verrou.
* **Confiance dans le certificat :** la clé du certificat de l'installation est retenue la première fois ou appairée avec le QR de Studio ; si elle change, la connexion est refusée et tu es prévenu.
* **Huit langues** (anglais, espagnol, allemand, français, italien, japonais, chinois et portugais du Portugal), choisies dans *Plus > Langue* ou suivant le téléphone, avec une aide pour chaque écran.
* **Configurer un nœud de terrain par Bluetooth, et son code d'appairage :** Plus > Configurer un nœud trouve les nœuds qui s'annoncent, se connecte avec un utilisateur du nœud ou crée son administrateur avec le code de configuration, et règle son nom, son Wi-Fi, son adresse, son broker et son mode Bluetooth ; ensuite il cherche de nouveau le nœud et dit s'il a rejoint le réseau ou pourquoi il ne l'a pas fait. Il affiche le code QR d'un nœud (son nom et l'adresse du serveur, sans secret) et en lit un avec la caméra. Il suit l'app Android ; les règles sont testées, la radio et la caméra n'ont pas été essayées sur un iPhone.
* **La santé des nœuds :** Plus > Santé des nœuds (opérateurs et administrateurs) montre ce que chaque nœud rapporte (durée de marche, cause du redémarrage, mémoire, liaison, dernière erreur) et les avertissements levés par le serveur, les nœuds à regarder en premier.
* **Contrôle des nœuds (administrateurs) :** Plus > Contrôle des nœuds redémarre, met en pause, reprend, met en veille, identifie, demande un diagnostic ou active et termine la maintenance d'un nœud ou de tous ; les ordres délicats demandent de retaper le nom du nœud, et la ligne de chaque nœud montre jusqu'où il est allé. Rien n'efface les réglages ou les identifiants ni n'éteint un nœud.
* **Le configurateur d'un nœud, dans l'app :** Plus > Configurer les nœuds ouvre la page propre du nœud (par son adresse sur le réseau de la maison, ou par le serveur depuis n'importe où), limitée à ce nœud. Enregistrer un fichier depuis la page (l'export des réglages) n'est pas encore porté. Quand le serveur sert les panneaux des nœuds depuis une origine à part, l'application lui demande un ticket à usage unique et y ouvre le panneau, en confirmant ton identité si le serveur l'exige.
* **Les appareils qui se connectent et le plan du radar :** *Alarmes > Connexions* liste les appareils et apps vus par le serveur ; *Plus > Radar* dessine le site tel que Studio l'a conçu, en 2D, avec les personnes suivies par les radars (la vue 3D de l'app Android n'est pas encore portée).
* **Présence et une photo dans l'avis (les deux désactivés jusqu'à ton choix) :** un interrupteur laisse le téléphone dire au serveur seulement le mot *à la maison* ou *absent* quand il franchit le cercle du rappel à la sortie (le lieu ne quitte jamais le téléphone ; le serveur doit avoir activé son option « Présence par personne ») ; un autre ajoute à l'avis d'une caméra qui ne répond plus sa photo, demandée à ton propre serveur et jamais via un service de push.
* **Masquer le texte des notifications (désactivé jusqu'à ton choix) :** la notification indique seulement qu'il y en a une nouvelle, même téléphone déverrouillé ; le texte et la photo se voient en ouvrant l'app. La voix des alarmes dit alors seulement qu'il y a une nouvelle notification. Pour les push reçus app fermée, une extension de service de notification s'en charge ; elle exige une signature avec le groupe d'apps. Non essayé sur un iPhone.
* **Mettre à jour la machine depuis le téléphone (administrateurs) :** Plus > Mettre à jour la machine montre si le serveur et l'assistant l'autorisent (désactivé par défaut : l'interrupteur éteint, rien n'est proposé), liste les programmes qui peuvent être mis à jour, présente un aperçu avec la version installée et la version publiée et un plan à usage unique avec compte à rebours, et l'applique une fois le nom du projet tapé, avec ta preuve d'identité et le code à usage unique de l'administrateur ; les étapes et le journal du travail se suivent en direct et chaque refus du serveur est dit en mots simples.
* **Modes d'armement du serveur (Absent, À la maison, Nuit) :** quand le serveur a les modes d'armement activés (Studio, Configuration > Sécurité), le bouton d'armement de l'écran d'état ouvre un sélecteur pour armer dans un mode, passer de l'un à l'autre ou désarmer ; un mode sans rien d'attribué demande une confirmation, un passage à un mode qui protège moins demande le PIN comme un désarmement, et l'état montre le mode en vigueur. Armer depuis l'état désarmé exécute d'abord la vérification avant armement, comme un armement simple. Modes éteints, l'application arme et désarme comme avant. Elle suit l'application Android ; le code et ses tests sont écrits et n'ont été ni compilés ni essayés sur un iPhone.
* **Solaire, batteries et réseau électrique, pour les administrateurs et les opérateurs :** Plus > Solaire montre les totaux (soleil, consommation, état de charge, réseau) et chaque onduleur et batterie avec ses valeurs, cellules, compteurs et journal d'événements ; Plus > Électrique montre l'entrée réseau, les circuits et les bus continu avec les commutateurs ; Plus > Maintenance des batteries (administrateurs seulement) propose les opérations simples sur une batterie Pylontech en deux étapes (le nœud vérifie, l'écran montre exactement ce qui sera fait, et l'écriture n'a lieu qu'après avoir saisi à nouveau le numéro de série). Les écrans interrogent de nouveau toutes les quelques secondes, à un rythme gardé dans un fichier de configuration. Elle suit l'application Android ; le code et ses tests sont écrits et n'ont été ni compilés ni essayés sur un iPhone. Chaque module de batterie montre son état en icône, mot et couleur et toutes ses cellules (tension et barre), avec un clignotement doux en cas de défaut qui reste fixe avec Réduire les animations.
* **Météo, réseau, recherche de nœuds, services et sécurité :** Plus > Météo montre le temps d'un lieu que vous choisissez (maintenant, la pluie de l'heure suivante, 48 heures, dix jours, air, pollen, soleil et lune) avec un radar de pluie et de nuages en direct ; seules les coordonnées du lieu quittent le téléphone et le serveur n'intervient pas. Plus > Réseau montre internet, les appareils, les coupures et ce qui a changé ; les écrans Solaire et Électrique portent un panneau qui cherche des nœuds sur le réseau. Plus > Services liste les programmes et les nœuds de terrain, actifs ou non. Plus > Sécurité gère le second facteur du compte, les sessions ouvertes et la façon dont le serveur voit le téléphone (pour les administrateurs aussi le VPN de la maison et l'adresse dynamique ; la clé privée d'un appareil est montrée une fois, jamais conservée, et la copier est désactivé sauf si les réglages le permettent). Une alarme solaire, de batterie ou électrique ouvre son écran depuis son détail. Elle suit l'application Android ; le code et ses tests sont écrits et n'ont été ni compilés ni essayés sur un iPhone.
* **Tout le système sur l'écran d'état, et une fenêtre pour les alarmes :** l'écran d'état compte les nœuds de tous les types (radar, solaire, électrique, centrale d'alarme, panneau mural), pas seulement les nœuds radar du flux en direct, et un appui ouvre leur santé ; tant qu'une alarme attend une personne, une bannière pulse sur tous les écrans sauf les alarmes (rouge et rapide pour une alarme critique, ambre pour les autres, immobile si le téléphone est réglé pour moins de mouvement), dit quelle est la pire alarme et combien attendent, et permet d'ouvrir les alarmes, de confirmer depuis la bannière ou de la fermer jusqu'à l'arrivée d'une autre alarme. Le téléphone indique aussi au serveur la langue de l'application lors de l'enregistrement pour le push, afin que l'avis soit écrit dans cette langue. Elle suit l'application Android ; le code et ses tests sont écrits et n'ont pas été essayés sur un iPhone.
* **Ouvrir la caméra depuis un avis, et un widget en route :** un avis à propos d'une caméra (une qui ne répond plus, ou une alarme levée par une caméra) porte l'action « Ouvrir la caméra » ; la toucher amène l'application sur l'onglet Caméras avec cette caméra en plein écran. Ce que dit un widget de l'écran d'accueil (armé, désarmé ou pas de données) est prêt dans le noyau dans les huit langues, et son code attend dans `docs/widget` qu'un Mac le construise comme cible ; comme la tuile de l'application Android, il ne fait qu'afficher et ouvrir l'application, il n'arme ni ne désarme jamais. Elle suit l'application Android ; le code et ses tests sont écrits et n'ont pas été essayés sur un iPhone.
* **Un téléphone de confiance, désactivé jusqu'à ce que tu l'actives :** quand l'administrateur l'autorise dans Studio, un interrupteur dans Plus > Verrouillage avec le téléphone fait créer au téléphone une paire de clés dans le Secure Enclave (elle ne peut pas être exportée et ne fonctionne que téléphone déverrouillé), enregistrer la moitié publique auprès du serveur et renouveler la session en signant un défi à usage unique au lieu de redemander le mot de passe et le code. Un téléphone que le serveur ne connaît plus oublie son identifiant, un téléphone verrouillé réessaie plus tard, et désactiver l'interrupteur ou se déconnecter fait oublier le téléphone par le serveur. Elle suit l'application Android ; les règles sont testées avec un faux serveur et une fausse clé, et le Secure Enclave lui-même n'a pas été essayé sur un iPhone.
* **Les alarmes sur une Apple Watch, désactivées par défaut :** un interrupteur dans les réglages de la voix des alarmes envoie les avis que tu verrais (seulement le titre et le texte, jamais un avis que tu as choisi de masquer) à une montre appairée qui exécute l'app Apple Watch d'ARMOR-WATCH, laquelle peut confirmer une alarme d'un toucher ; le téléphone n'agit sur cette confirmation que pour une alerte qu'il vient d'envoyer, une fois, avec sa propre session. Les messages sont ceux du contrat d'ARMOR-WATCH, les mêmes que l'app Android envoie à une montre Wear OS, et sont testés sur un Mac en CI ; l'app Apple Watch voyage dans cette app (le projet Xcode l'intègre et la CI compile les deux pour le simulateur), et rien de tout cela n'a jamais tourné avec une vraie montre.
* **Des graphiques solaires repliables :** l'écran Solaire dessine l'historique qu'ARMOR-SERVER conserve du parc complet, de chaque pack, de chaque batterie et de ses cellules et de chaque onduleur, de 1 heure à 30 jours, en sections que le téléphone mémorise. Compilé et testé uniquement par l'intégration continue ; jamais lancé sur un iPhone.
* **Mode maintenance des batteries (administrateurs et opérateurs ; pas encore compilé : en attente d'un Mac) :** Plus > Mode maintenance des batteries met un groupe en service pendant qu'un module est retiré un moment, pour de bon, remplacé, ajouté ou déplacé vers un autre groupe ou nœud, pour qu'un groupe qui ne rapporte plus ne soit pas pris pour en panne. Tu ouvres une session (le module de la liste ou par son étiquette, lue avec la caméra), tu suis les phases, tu lis les avertissements avant la première étape, tu réponds aux questions du nœud et tu n'enregistres une batterie neuve qu'en lisant son étiquette (jamais tapée, et jamais deux fois : un numéro de série qui est ailleurs est refusé). Une batterie qui se déplace, ce sont deux sessions liées, et une batterie restée en chemin est listée et signalée en haut. Une batterie sans numéro de série lisible reçoit une clé que tu inventes, qui commence par `SYN-`. L'Apple Watch est prévenue de chaque événement et l'écran te le rappelle chaque heure quand le temps est dépassé (jamais une alarme). Rien n'est jamais envoyé à une batterie.

## 🧩 Rôle dans A.R.M.O.R.

ARMOR-IOS-CONTROL est la fenêtre de l'iPhone sur le même [ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER) que celui d'[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO) et d'[ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL) : il lit et ordonne par lui et rien d'autre, et parle le même contrat que l'app Android.

| Nom | Comment | À quoi ça sert |
|---|---|---|
| ARMOR-SERVER | HTTP `/api/v1`, MJPEG | Tout ce que l'app lit et commande ; elle ne parle à rien d'autre |
| ARMOR-ANDROID-CONTROL | même contrat | `ios_lint.py` vérifie que l'app n'appelle que des chemins appelés par le client Android |
| ARMOR-STUDIO | QR | Apparie la clé du certificat de l'installation |

## 🏛️ Architecture

<p align="center">
  <img src="images/architecture.svg" alt="Architecture de ARMOR-IOS-CONTROL : qui l'appelle, ce qu'il contient et de quoi il dépend" width="100%">
</p>

## 🔒 Sécurité et protection

| Menace | Défense |
|---|---|
| Le mot de passe sur le téléphone | Jamais conservé : *Se souvenir de moi* ne garde que le nom d'utilisateur, dans le Keychain de ce téléphone, jamais sauvegardé ; la session est un cookie HttpOnly du serveur |
| Un ordre critique avec le téléphone en d'autres mains | Face ID, Touch ID ou le code avant d'armer, désarmer, couper une sirène, déverrouiller et les autres ordres critiques ; l'administrateur peut l'exiger, jamais abaisser ton choix ; un téléphone sans code n'est jamais exclu |
| Un certificat changé ou falsifié | La clé du certificat de l'installation est mémorisée la première fois ou appariée avec le QR de Studio ; si elle change, la connexion est refusée et tu es prévenu |
| Le mot de passe envoyé en clair | HTTP en clair seulement pour une adresse de réseau privé ou loopback (`NSAllowsLocalNetworking`) ; tout le reste exige https, sinon l'app refuse d'envoyer le mot de passe |
| Un mot de passe de caméra sur le téléphone | Les caméras passent par le serveur : l'app n'a ni mot de passe de caméra ni adresse RTSP |
| Un lecteur change quelque chose | Le rôle *lecteur* ne fait que regarder : tout bouton qui change quelque chose est désactivé ; le serveur revérifie |
| L'assistant arme ou désarme par erreur | Des ordres écrits (le micro du clavier dicte), ou un ordre parlé seulement si tu l'actives (désactivé par défaut) ; armer et désarmer exigent une confirmation liée à toi, derrière le verrouillage du téléphone |

Les textes d'autorisation (Face ID, réseau local, Bluetooth, caméra, microphone et position, « toujours » compris) existent dans les huit langues. La position n'est demandée que pour le rappel en quittant la maison ; elle ne quitte pas le téléphone, sauf le mot à la maison ou dehors si tu actives le partage de ta présence. Rien de tout cela n'a tourné sur un iPhone : Face ID, le Keychain et les règles de certificat ne sont pas testés sur un appareil. Lis [docs/CLIENT_BOUNDARY.md](docs/CLIENT_BOUNDARY.md) et [SECURITY.md](SECURITY.md).

## 🔌 Interfaces

C'est un client : il appelle 81 chemins d'ARMOR-SERVER (`tools/ios_lint.py` les compte et vérifie que le client Android les appelle aussi) et découpe le flux MJPEG des caméras avec son propre analyseur (`MjpegParser.swift`).

| Partie | Ce qu'elle règle |
|---|---|
| Deux adresses | La privée sur le Wi-Fi de la maison et celle pour l'extérieur (un nom DNS dynamique ou le VPN) en données mobiles ; si l'une ne répond pas, l'autre est essayée et le message dit ce qui a échoué (`Reach.swift`, `Connector.swift`) |
| Caméras | Une grille où seules les images à l'écran tournent, une vue complète avec une croix pour bouger la caméra et un instantané, et un flux redemandé avec des attentes croissantes en cas de coupure |
| Push | Les alarmes n'atteignent une app fermée que par push (`Push.swift`, Firebase), et seulement si le serveur a le push activé et que l'installation apporte son propre `GoogleService-Info.plist` ; non essayé |

## ⚙️ Configuration

| Nom | Valeur | Ce qu'elle règle |
|---|---|---|
| iOS | 16.0+ | Version minimale, définie dans `project.yml` |
| Xcode / Swift | 15+ / 5.9+ | Pour compiler l'app / pour lancer les tests |
| `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` | 0.1.9, 13 | La version de l'app, de `project.yml` |
| `GoogleService-Info.plist` | pour le push | Le fichier propre à l'installation, jamais gardé dans le dépôt |
| `pins_strict_chain` | on | Exiger aussi que la chaîne du serveur mène au certificat gardé lors de l'appairage (signée maillon par maillon) ; un appairage antérieur reste valable, avec un avis. Un interrupteur du panneau d'appairage des certificats le désactive |
| `scheme_memory` | activé | Rien n'est envoyé en http non chiffré à un hôte qui a répondu en https ; oublié quand l'adresse change dans les réglages ou que les certificats gardés sont oubliés |

Dans l'app : les deux adresses, *Se souvenir de moi*, le verrouillage du téléphone et la langue (les huit langues ou suivre le téléphone) dans *Plus > Langue*.

## 🚀 Démarrage rapide

**Prérequis:** un Mac avec Xcode 15+ et iOS 16+ pour compiler l'app ; Swift 5.9+ (macOS ou Linux) pour les tests ; Python 3.11 pour les contrôles.

```sh
swift test                  # 731 tests of ArmorCore (macOS or Linux)
python tools/ios_lint.py    # structure, eight languages, contract (any system)
xcodegen generate           # then open ARMOR-IOS-CONTROL.xcodeproj in Xcode (on a Mac)
```

Le projet Xcode est généré depuis `project.yml` avec XcodeGen. Choisis une équipe de signature, ajoute l'icône de l'app et, pour le push, le `GoogleService-Info.plist` de l'installation (jamais conservé dans le dépôt). Voir la [frontière du client](docs/CLIENT_BOUNDARY.md).

**Un iPhone sans compte Apple Developer :** le workflow manuel *iOS unsigned build* (Actions > Run workflow) compile l'application pour le simulateur et empaquette un IPA sans signature ; les deux sont conservés comme artefacts, avec leur SHA-256 dans le résumé de l'exécution. Télécharge l'IPA, vérifie sa somme de contrôle et signe-le toi-même avec ton identifiant Apple dans AltStore ou Sideloadly (My Apps > + > l'IPA) : la signature dure 7 jours et se renouvelle depuis le même outil, et les notifications push ne fonctionnent pas dans une version signée ainsi. Rien de cela n'a tourné sur un vrai iPhone.

## 🧪 Tests

```sh
swift test                  # macOS or Linux
python tools/ios_lint.py    # any system, no Mac needed
python -I tools/armor_ci_validate.py
```

| Fichier de tests | Tests | Ce qu'il couvre |
|---|---|---|
| `ControllerTests.swift` | 15 | Les cas d'usage du contrôleur |
| `ClientTests.swift` | 15 | Le lien avec le serveur et son analyse |
| `LockTests.swift` | 12 | Le verrouillage du téléphone |
| `ModelsTests.swift` | 12 | Les modèles lus depuis le serveur |
| `ReachTests.swift` | 11 | Le choix entre les deux adresses |
| `SecurityTests.swift` | 8 | Le coffre de session et la confiance dans le certificat |
| `EndpointTests.swift`, `MjpegTests.swift`, `TranslatorTests.swift` | 7 + 10 + 7 | L'analyse d'adresses, le découpage MJPEG et le traducteur |
| `ResponseLimitTests.swift` | 2 | La réponse la plus longue que l'app accepte d'un serveur |
| `SimulationScenarioTests.swift` | 18 | L'app de bout en bout face à un serveur simulé et une montre simulée : connexion, armement, alarmes, une alarme confirmée sur la montre, coupures et refus |
| `OpenCameraTests.swift`, `TrustedPhoneTests.swift`, `AlarmBannerTests.swift` | 8 + 18 + 10 | L'action caméra d'un avis, le téléphone de confiance (ses règles, avec un faux serveur et une fausse clé) et la fenêtre d'alarme |
| `ElevationFormTests.swift`, `QrImageTests.swift` | 3 + 5 | La feuille de la nouvelle preuve d'identité et le QR code d'appairage dessiné et relu comme image (les 5 du QR demandent un Mac) |
| `NodeBleTests.swift`, `NodeHealthTests.swift` | 17 + 5 | Le canal Bluetooth d'un nœud (trames, requêtes, code de configuration, réglages, SHA-256) et la santé des nœuds |
| `SessionAndScreensTests.swift` | 14 | Les écrans n'affirment rien de non lu : état et droits lus un par un, alarmes tardives toujours en cours, passage entre les deux adresses, file de la montre, boutons des notifications |
| `NodeControlTests.swift`, `ConnectionsTests.swift`, `NodePanelTests.swift`, `SiteDesignTests.swift` | 8 + 2 + 6 + 11 | Le contrôle des nœuds, les connexions, l'adresse de la page d'un nœud et le plan du radar |
| `PolicyTests.swift`, `AlarmCodesTests.swift`, `AlarmFactsTests.swift` | 6 + 4 + 7 | La politique d'alarme et les codes d'alarme |
| `SolarTests.swift`, `BatteryTests.swift`, `ElectricalTests.swift`, `ScreenPollingTests.swift`, `EquipmentClientTests.swift`, `AlarmRouteTests.swift`, `NetworkTests.swift`, `WeatherTests.swift`, `ServicesSecurityTests.swift` | 14 + 10 + 5 + 3 + 10 + 2 + 9 + 11 + 8 | Solaire, batteries, réseau électrique et appels du client |

Les 731 tests utilisent des données d'un vrai serveur. `tools/ios_lint.py` réussit sans Mac : 133 fichiers Swift, 1793 phrases en 8 langues, 86 chemins du serveur. Aucun test ne tourne sur un appareil.

## 🏗️ Compilation et publication

Le projet Xcode est généré depuis `project.yml` avec XcodeGen : choisis une équipe de signature, ajoute l'icône de l'app à `App/Resources/Assets.xcassets/AppIcon.appiconset` et, pour le push, le `GoogleService-Info.plist` de l'installation. Il n'a jamais été compilé dans Xcode.

## 🩺 Dépannage

| Tu vois | Parce que | Fais |
|---|---|---|
| La connexion est refusée et tu es prévenu | La clé du certificat de l'installation a changé | Apparie de nouveau avec le QR de Studio si tu l'as changé exprès |
| Aucune des deux adresses ne répond | Mauvaise adresse, pas de réseau, ou http vers un lieu hors de la maison (refusé : le mot de passe n'est pas envoyé en clair) | Vérifie les deux adresses ; utilise https hors de la maison |
| `wrong_pin`, `pin_locked`, `pin_not_set` | Le serveur refuse le PIN de désarmement ; l'app affiche le code dans ta langue | Saisis de nouveau le PIN ou attends la fin du blocage ; définis-le dans Studio |

## 📂 Structure du dépôt

<p align="center">
  <img src="images/repository-structure.svg" alt="Structure du dépôt de ARMOR-IOS-CONTROL" width="100%">
</p>

<details>
<summary>Version texte de l'arborescence</summary>

```text
ARMOR-IOS-CONTROL/
├── Sources/ArmorCore/                   les règles de l'app : un paquet Swift
├── App/                                 les écrans SwiftUI et les parties qui exigent un iPhone
├── Tests/                               731 tests et données d'un vrai serveur
├── docs/                                les guides de ce dépôt
├── tools/                               les contrôles CI partagés et les outils du projet
├── .github/                             workflow CI et modèles d'issues et de pull requests
├── images/                              bannière, icône et les deux images de ce README
├── NoticeService/                       le service qui masque le texte d'un push sur demande
├── Radar/                               la page radar de l'écran météo
├── armor.project.json                   manifeste : version, rôle, maturité, commande de build
├── CHANGELOG.md                         ce qui a changé à chaque version
├── SECURITY.md SUPPORT.md LICENSE       politique de sécurité, support et licence
├── CONTRIBUTING.md CODE_OF_CONDUCT.md   comment contribuer et le code de conduite
├── Package.swift                        le paquet Swift : ArmorCore et ses tests
├── project.yml                          XcodeGen : le projet Xcode en est généré
└── .gitattributes .gitignore            réglages Git
```

</details>

## 🗺️ Feuille de route et limites connues

**Limites connues aujourd'hui**

* Rien n'a tourné sur un iPhone : les écrans SwiftUI n'ont pas été compilés dans Xcode ; Face ID, le Keychain, les règles de certificat, la caméra en direct, les sons des avis, la voix et le push via Firebase ne sont pas testés.
* Seules les règles (`ArmorCore`) sont testées, et seulement sous Linux.
* L'app ne surveille pas en arrière-plan : iOS ne laisse pas une app fermée interroger le serveur.

**Ensuite**

* Compiler les écrans dans Xcode et lancer l'app sur un iPhone contre le banc d'essai CM5.
* Essayer Face ID, le Keychain, les règles de certificat, la caméra en direct et le push.

## 🌍 Langues

Le README et les textes existent en anglais, espagnol, français, italien, allemand, chinois, japonais et portugais européen.

## 🔗 Projets liés

**A.R.M.O.R.** (Autonomous Radar & Multimodal Observation Range) est un système de sécurité périmétrique composé de dépôts indépendants. Chacun a sa propre version, ses propres tests et son propre README ; voici la famille :

* **[ARMOR-COMMON](https://github.com/JuanenRac/ARMOR-COMMON)** - Contrats de messages, validateurs, vecteurs de conformité et types générés
* **[ARMOR-NODE-RADAR](https://github.com/JuanenRac/ARMOR-NODE-RADAR)** - Firmware du nœud de terrain pour ESP32-S3 avec trois radars et son propre panneau web
* **[ARMOR-NODE-SOLAR](https://github.com/JuanenRac/ARMOR-NODE-SOLAR)** - Protocoles des onduleurs et batteries solaires et messages d'un nœud passerelle
* **[ARMOR-NODE-ELECTRICAL](https://github.com/JuanenRac/ARMOR-NODE-ELECTRICAL)** - Nœud électrique : compteurs, le message des mesures du réseau et les règles de commutation
* **[ARMOR-NODE-ALARM](https://github.com/JuanenRac/ARMOR-NODE-ALARM)** - Nœud et centrale d'alarme : zones, armement, temporisations, sirène et PIN, avec ou sans le serveur
* **[ARMOR-NODE-HMI](https://github.com/JuanenRac/ARMOR-NODE-HMI)** - Panneau tactile : l'état du système sur un écran mural, armer et acquitter, et la maison de l'assistant vocal
* **[ARMOR-NODE-SOLAR-HMI](https://github.com/JuanenRac/ARMOR-NODE-SOLAR-HMI)** - Écran tactile solaire : les batteries et les onduleurs tels qu'ARMOR-SERVER les connaît (tourne sur sa vraie carte)
* **[ARMOR-NETWORK](https://github.com/JuanenRac/ARMOR-NETWORK)** - Le réseau local : ses appareils, internet et ce qui change
* **[ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER)** - Coordinateur central : télémétrie, alarmes, appareils, relevés solaires et caméras
* **[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO)** - Console web : caméras, radar, alarmes, énergie solaire et concepteur de site 2D/3D
* **[ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL)** - Client Android de l'opérateur avec radar 2D/3D en direct
* **ARMOR-IOS-CONTROL** (ce dépôt) - Client opérateur iPhone
* **[ARMOR-WATCH](https://github.com/JuanenRac/ARMOR-WATCH)** - Client montre minimal : avis d'alarme et confirmation d'alarme
* **[ARMOR-SERVER-AI](https://github.com/JuanenRac/ARMOR-SERVER-AI)** - Politique d'inférence visuelle qui explique ses décisions et n'agit jamais
* **[ARMOR-VISION](https://github.com/JuanenRac/ARMOR-VISION)** - Zones de caméra, masques et règles de détection pour la Jetson Orin NX
* **[ARMOR-VOICE-AI](https://github.com/JuanenRac/ARMOR-VOICE-AI)** - Intentions vocales hors ligne avec une confirmation impossible à falsifier
* **[ARMOR-HARDWARE](https://github.com/JuanenRac/ARMOR-HARDWARE)** - Boîtiers, électronique et matrice d'acceptation sur banc
* **[ARMOR-DEVOPS](https://github.com/JuanenRac/ARMOR-DEVOPS)** - Déploiement, banc d'essai CM5, sauvegarde et TLS
* **[ARMOR-SIMULATOR](https://github.com/JuanenRac/ARMOR-SIMULATOR)** - Simulateur de télémétrie hors ligne avec des pannes reproductibles
* **[ARMOR-UPDATER](https://github.com/JuanenRac/ARMOR-UPDATER)** - Détecte, installe et met à jour les propres dépôts de l'écosystème
* **[ARMOR-DOCS](https://github.com/JuanenRac/ARMOR-DOCS)** - Architecture, base de sécurité et matrice des capacités

## 📚 Documentation

* [Limites du client](docs/CLIENT_BOUNDARY.md) : ce que le client fait et ne fait jamais, et comment le compiler
* [Matrice des capacités : ce qui est prouvé et ce qui ne l'est pas](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/CAPABILITY_MATRIX.md)
* [Catalogue des projets : versions et dépendances entre les dépôts](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/PROJECT_CATALOG.md)
* [Historique des modifications de ce dépôt](CHANGELOG.md)

## 🤝 Contribuer et communauté

* Avant une pull request, lance `swift test` and `python tools/ios_lint.py` and `python -I tools/armor_ci_validate.py` : il doit réussir. Voir [CONTRIBUTING.md](CONTRIBUTING.md) et le [code de conduite](CODE_OF_CONDUCT.md).
* Le README existe en huit langues et est généré à partir des sources d'ARMOR-DOCS : une modification du texte se fait là-bas.
* Une modification d'un message entre composants commence dans ARMOR-COMMON.
* Ne décrivez pas comme fonctionnant sur une carte ce qui a seulement été compilé.
* Signalez une vulnérabilité en privé : [SECURITY.md](SECURITY.md). Questions, idées et rapports : electrohobby3d@gmail.com ([SUPPORT.md](SUPPORT.md)).

## 👤 AUTEUR

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 LICENCE

GPL-3.0-or-later - voir [LICENSE](LICENSE).
