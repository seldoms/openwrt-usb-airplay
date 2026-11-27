<div align="center">

# 🎵 OpenWrt USB AirPlay

[简体中文](README.md) · [English](README.en.md) · **Français** · [Русский](README.ru.md)

### Le jour, il route les paquets. Le soir, il passe les disques.

**Un routeur OpenWrt · Une enceinte USB · Un clic sur AirPlay**

![ARM64](https://img.shields.io/badge/ARM64-musl-009688?style=for-the-badge)
![AirPlay](https://img.shields.io/badge/AirPlay-1_%2B_2_trial-111111?style=for-the-badge&logo=apple)
![USB Audio](https://img.shields.io/badge/USB_Audio-Userspace-7C3AED?style=for-the-badge)
![Status](https://img.shields.io/badge/STATUS-Experimental-FF6B35?style=for-the-badge)

**Pas de pilote audio dans le noyau ? Le son passera par l’espace utilisateur.**

[Pourquoi ?](#why) · [Comment ça marche](#how-it-works) · [Démarrage](#quick-start) · [Essai AirPlay 2](#airplay-2) · [Limites](#limitations) · [Version expérimentale](#experimental-release)

**[Télécharger la v0.1.0 · AirPlay 1 · ARM64 musl](https://github.com/seldoms/openwrt-usb-airplay/releases/tag/v0.1.0)**

</div>

---

<a name="why"></a>

## 🍎 Au départ, on voulait juste faire chanter l’enceinte

L’idée est simple : **l’enceinte USB est déjà branchée au routeur. Pourquoi ne pas y envoyer directement de la musique depuis un iPhone, un iPad ou un Mac, via AirPlay ?**

Pas question de laisser tourner un ordinateur de plus pour une enceinte qui ne demandait rien à personne. Le routeur est déjà allumé en permanence et il a un port USB. Il vient de décrocher un deuxième boulot.

Premier candidat : [AirConnect](https://github.com/philippe44/AirConnect). Le nom promet, mais c’est une **passerelle d’AirPlay vers des lecteurs réseau UPnP, Sonos ou Chromecast**. Elle ne sait pas piloter une enceinte branchée en USB au routeur.

[Shairport Sync](https://github.com/mikebrady/shairport-sync) sait recevoir AirPlay. Restait un petit détail : faire sortir du son.

## 🧱 L’USB dit bonjour, le noyau reste muet

Sur le matériel testé :

| Vérification | Résultat |
| --- | --- |
| Énumération USB | `HIFI MINI HD SOUND` est visible |
| Interface audio | UAC1 standard, capable de transporter de l’audio |
| `/dev/snd` | Absent |
| Module audio du noyau | Absent |
| Dépôts de paquets disponibles | Aucun module compatible avec le noyau personnalisé |

Le routeur tourne sous une version personnalisée d’ImmortalWRT, noyau `6.12.80`. L’installation habituelle demande ALSA et `kmod-usb-audio`, mais le micrologiciel n’inclut pas le module et les dépôts ne proposent pas de paquet compatible.

**Voir un appareil USB, ce n’est pas savoir lui parler.** Et greffer un module compilé pour un autre noyau n’est pas une solution.

Retour sur GitHub : existe-t-il un lecteur capable de parler directement à l’USB, sans module audio du noyau ?

<a name="how-it-works"></a>

## 🔓 En direct vers l’USB, depuis l’espace utilisateur

On a ressorti un projet de 2012 : [Themaister/libmaru](https://github.com/Themaister/libmaru).

Grâce à **libusb**, il assure la lecture USB Audio en espace utilisateur, sans ALSA ni modules `snd`. L’autre bibliothèque envisagée, libuac, ne gérait que l’entrée audio.

Plutôt que de recopier un exemple à l’aveugle, on a commencé par examiner les descripteurs USB de l’enceinte :

- VID / PID : `e5b7:0811`.
- UAC1, USB full-speed.
- PCM stéréo 16 bits, fréquence fixe de **48 kHz**.
- Point de terminaison de lecture `0x02`, sans contrôle de la fréquence d’échantillonnage annoncé.

La recette :

1. **Réserver l’interface de contrôle.** En l’absence de pilote noyau, libmaru ne revendiquait pas explicitement cette interface. L’adaptation ajoute cette étape.
2. **Respecter ce que l’enceinte sait faire.** Elle fonctionne à 48 kHz fixes. Puisqu’elle n’annonce pas le contrôle de fréquence, on ne lui envoie pas la requête `SET_CUR` correspondante.
3. **Entendre quelque chose, enfin.** On compile le lecteur dans un conteneur Alpine ARM64, on le transfère au routeur, puis on joue une seconde de son à faible volume. Le lecteur se termine normalement, et le son est bien audible sur place.
4. **Brancher AirPlay.** Shairport Sync 4.3.6 écrit le PCM sur `stdout`. libsoxr convertit le flux de 44,1 à 48 kHz avant de le passer à libmaru.
5. **Annoncer l’enceinte.** L’Avahi déjà présent sur le routeur annonce le nom AirPlay en mDNS sur l’interface du réseau local.
6. **En faire un service.** Les fichiers restent dans un répertoire persistant ; `procd` supervise le récepteur et le lecteur. Ils démarrent et s’arrêtent ensemble, et le service repart après une défaillance.

On sélectionne l’enceinte sur l’appareil Apple, la musique démarre. Le routeur vient officiellement de prendre les platines. 🎉

```mermaid
flowchart LR
    A[🍎 iPhone / iPad / Mac] -->|AirPlay classique| B[Shairport Sync]
    B -->|44,1 kHz · S16LE · stéréo| C[Rééchantillonnage libsoxr]
    C -->|48 kHz · S16LE · stéréo| D[libmaru + libusb]
    D -->|Transferts USB isochrones| E[🔊 Enceinte USB]
```

> Seule la bibliothèque de lecture libmaru est utilisée, pas sa passerelle CUSE / OSS. Pas besoin de FUSE ni de CUSE.

## 🧪 Ça joue vraiment ? Les preuves

| Vérifications avec AirPlay classique | Résultat |
| --- | --- |
| Son de test USB à faible volume | ✅ Entendu sur place |
| Musique envoyée depuis un appareil Apple | ✅ Lecture confirmée |
| Nom personnalisé en chinois | ✅ Découverte mDNS confirmée |
| Répertoire persistant et démarrage automatique | ✅ Configurés |
| Arrêt / démarrage du service et nettoyage du processus de lecture | ✅ Vérifiés |
| Rétablissement après l’arrêt forcé du lecteur | ✅ Vérifié |
| Lecture après un redémarrage complet du routeur | ⏳ Non testée |
| Reprise après débranchement et rebranchement USB | ⏳ Attente et détection prévues, non testées |
| Lecture prolongée et synchronisation audio-vidéo | ⏳ Pas entièrement validées |

Matériel testé : **ImmortalWRT r0-33de2be / Linux 6.12.80 / ARM64 musl**, avec l’enceinte JieLi `HIFI MINI HD SOUND`.

**AirPlay 2 :** sur cette configuration, un Mac a découvert l’enceinte, s’y est connecté et a diffusé du son. Un décalage perceptible d’un peu plus d’une seconde a été signalé, sans mesure de bout en bout. Les reconnexions répétées, la lecture prolongée et la synchronisation multiroom restent à valider.

<a name="quick-start"></a>

## 🚀 À votre routeur de donner de la voix

Pour une première installation, vous pouvez utiliser la variante AirPlay 1 ci-dessous. Si votre Mac ne trouve pas l’enceinte ou se connecte mal, essayez la [variante AirPlay 2 indépendante](#airplay-2). Cela ne dispense pas de vérifier la découverte et la connectivité sur le réseau local.

### 1. Vérifier le matériel

Le lecteur et la détection du service ciblent l’enceinte `e5b7:0811` et le format audio décrits ci-dessus. **Pour un autre modèle USB, il faut d’abord examiner ses descripteurs et adapter le lecteur : ce n’est pas un pilote universel.**

Sur le routeur, il faut un environnement ARM64 avec musl, l’accès à `/dev/bus/usb`, un service Avahi actif et les bibliothèques Avahi nécessaires. L’interface LAN par défaut est `br-lan`.

### 2. Compiler

Installez et démarrez Docker sur la machine de compilation, puis lancez :

```sh
sh build.sh
```

La compilation se déroule dans un conteneur Alpine ARM64 et écrit dans `dist/`. La révision source de Shairport Sync est fixée, mais les dépendances Alpine ne sont pas épinglées par empreinte de contenu. Un résultat identique octet pour octet n’est donc pas garanti.

> La compilation écrase les fichiers de `dist/`. Sauvegardez les binaires déjà validés que vous souhaitez conserver. Le paquet expérimental précompilé se trouve dans les [Releases](https://github.com/seldoms/openwrt-usb-airplay/releases).

### 3. Installer les fichiers

Arrêtez d’abord toute instance de lecture existante pour éviter que deux processus se disputent l’interface USB. Copiez ensuite les fichiers sur le routeur :

| Fichier local | Destination sur le routeur |
| --- | --- |
| `dist/shairport-sync`, `dist/maru-player` | `/opt/airplay-usb/` |
| `dist/lib/*` | `/opt/airplay-usb/lib/` |
| `openwrt/run.sh`, `openwrt/airplay.conf` | `/opt/airplay-usb/` |
| `openwrt/airplay-usb.init` | `/etc/init.d/airplay-usb` |

Sur le routeur :

```sh
chmod 700 /opt/airplay-usb/run.sh /opt/airplay-usb/maru-player /opt/airplay-usb/shairport-sync /etc/init.d/airplay-usb
/etc/init.d/airplay-usb enable
/etc/init.d/airplay-usb start
/etc/init.d/airplay-usb status
```

Connectez votre appareil Apple au même réseau local, lancez un morceau et sélectionnez **OpenWrt USB Speaker** dans la liste AirPlay.

### 4. Trouver un nom de scène à l’enceinte

Modifiez `/opt/airplay-usb/airplay.conf` :

```conf
general = {
 name = "La discothèque du salon";
 output_backend = "stdout";
 mdns_backend = "avahi";
 interface = "br-lan";
 port = 5000;
 volume_range_db = 45;
 default_airplay_volume = -20;
};
```

Conservez les autres réglages nécessaires, puis redémarrez le service :

```sh
/etc/init.d/airplay-usb restart
```

En chinois, en français, chic ou franchement douteux : le nom, c’est vous qui voyez. Pour le volume, commencez doucement. 🔈

<a name="airplay-2"></a>

## AirPlay 2 à l’essai

AirPlay 2 diffuse du son ; AirDrop transfère des fichiers. Pas le même métier. Cette variante utilise [Shairport Sync 5.6.3](https://github.com/mikebrady/shairport-sync/releases/tag/5.6.3) et [NQPTP 1.2.9](https://github.com/mikebrady/nqptp/releases/tag/1.2.9), avec la même version d’interface de mémoire partagée, `smi11`. La configuration impose AirPlay 2, sans repli silencieux sur AirPlay 1. La sortie `stdout` reste en PCM stéréo S16LE à 44,1 kHz pour alimenter la chaîne USB existante.

Démarrez Docker, puis lancez `sh build-airplay2.sh` sur le Mac. Les fichiers sont produits dans `build/airplay2/dist/`. **Pour cette version d’essai, compilation depuis les sources uniquement : pas de paquet binaire précompilé.** Le répertoire `dist/`, la version 0.1.0 et l’ancien service du routeur restent intacts. Ne réutilisez pas les scripts d’empaquetage de la 0.1.0 pour cette variante.

Avant le basculement manuel, vérifiez qu’Avahi et D-Bus sont actifs sur le routeur ARM64 musl, que `flock` est disponible, que `/dev/shm` est accessible en écriture, et qu’aucun autre service PTP n’occupe UDP `319/320`. Il faut aussi que TCP `7000` soit libre pour AirPlay. Le port de contrôle NQPTP, UDP `9000`, sert uniquement en local. N’ouvrez aucun port côté WAN : le paramètre mDNS `interface` ne remplace pas un pare-feu. Si un prérequis manque, laissez tourner l’ancien service.

1. Copiez les fichiers compilés dans le nouveau répertoire `/opt/airplay-usb2/`. Depuis ce répertoire, exécutez `sha256sum -c SHA256SUMS`, puis réglez `interface` dans `airplay.conf` sur l’interface LAN réelle, sans supprimer la section `stdout`. Exécutez `LD_LIBRARY_PATH="$PWD/lib" ./shairport-sync -V` et `LD_LIBRARY_PATH="$PWD/lib" ./nqptp -V` : les deux doivent indiquer `smi11`.
2. Installez `airplay-usb2.init` sous `/etc/init.d/airplay-usb2` et rendez-le exécutable. **Arrêtez l’ancienne version avant de lancer la nouvelle** : `/etc/init.d/airplay-usb stop`, puis `/etc/init.d/airplay-usb2 start`. Pour le premier essai, ne modifiez pas les réglages de démarrage automatique.
3. Sur le même réseau local de confiance, ouvrez **Centre de contrôle → Son** sur le Mac et choisissez **OpenWrt USB Speaker (AirPlay 2)**. Jouez un morceau, déconnectez-vous et reconnectez-vous plusieurs fois. Si l’enceinte n’apparaît pas, utilisez `dns-sd -B _airplay._tcp local.` sur le Mac et vérifiez l’isolation du réseau invité, les VLAN et le relais mDNS. Si l’enceinte est visible mais que la connexion échoue, recherchez les erreurs de Shairport Sync et NQPTP dans `logread` sur le routeur, puis vérifiez la connectivité LAN sur TCP `7000` et UDP `319/320`.
4. Pour revenir en arrière, lancez `/etc/init.d/airplay-usb2 stop`, puis `/etc/init.d/airplay-usb start`. Pas besoin de modifier l’ancienne configuration ni de redémarrer le routeur. La lecture depuis un Mac est confirmée sur la configuration testée ; les reconnexions répétées, la lecture prolongée et le multiroom restent à valider.

## 🛠️ Commandes du quotidien

```sh
/etc/init.d/airplay-usb status   # Afficher l’état
/etc/init.d/airplay-usb restart  # Redémarrer le service audio
/etc/init.d/airplay-usb stop     # Arrêter le service
/etc/init.d/airplay-usb disable  # Désactiver le démarrage automatique
logread | grep -E 'run.sh|shairport|USB audio'
```

- `procd` supervise l’ensemble : si le récepteur ou le lecteur USB s’arrête, l’autre est arrêté avant le redémarrage du service.
- Le tube nommé et le verrou se trouvent dans `/var/run/airplay-usb`. Les journaux vont dans le tampon circulaire du système ; pas de fichier de log qui grossit indéfiniment.
- Inutile de redémarrer le réseau ou d’ouvrir des ports sur le WAN.
- Pour conserver l’installation AirPlay 1 lors d’une mise à jour du micrologiciel, ajoutez `/opt/airplay-usb/` et `/etc/init.d/airplay-usb` à `/etc/sysupgrade.conf`. Après la mise à jour, vérifiez de nouveau l’ABI et les dépendances Avahi.

<a name="limitations"></a>

## 🚧 Même le meilleur DJ a ses limites

- **C’est une expérience validée sur un matériel précis**, pas un pilote USB Audio universel ni une distribution audio prête pour la production.
- La version 0.1.0 validée sur le matériel utilise **AirPlay classique (AirPlay 1)**. La variante AirPlay 2 ne garantit pas la synchronisation multiroom.
- AirPlay 2 ne veut pas dire « faible latence ». Le tampon négocié par la source et la file de sortie USB y contribuent. Sur le Mac testé, le ressenti dépasse une seconde, sans mesure de bout en bout. N’en faites pas la sortie audio de vos jeux ou de vos appels en temps réel.
- libmaru date un peu : la validation des descripteurs, la gestion des erreurs, la libération des ressources et la prise en charge d’autres appareils restent perfectibles.
- L’archive de la version expérimentale fournit des scripts d’installation et de désinstallation avec archivage. Ce n’est pas un paquet APK/IPK natif, et le gestionnaire de paquets ne suit pas les fichiers installés.

## 📦 Où se cache le code ?

```text
src/player.c                      Entrée PCM, rééchantillonnage, son de test
src/libmaru/                      Bibliothèque amont adaptée
src/libmaru/device-adaptation.patch  Différences par rapport à l’amont
openwrt/                          Services procd, scripts et configurations types
build.sh                          Compilation ARM64 avec Docker
build-airplay2.sh                 Compilation AirPlay 2 indépendante → build/airplay2/dist/
licenses/                         Licences et mentions de copyright amont
HANDOFF.md                        Résultats des essais et tâches restantes (en chinois)
```

Le correctif est déjà intégré aux sources : **ne l’appliquez pas une seconde fois**.

## 🙏 Les vrais patrons derrière les platines

| Projet | Rôle / provenance |
| --- | --- |
| [Shairport Sync](https://github.com/mikebrady/shairport-sync) | Récepteur AirPlay ; pour AirPlay 1, révision `046b59851315f706d8e449fb9305e9f029811a71` |
| [libmaru](https://github.com/Themaister/libmaru) | Lecture audio USB en espace utilisateur ; d’après `9a2ac0635f12485f15d68b90eed3f60ab9a86123` |
| [libusb](https://libusb.info/) | Accès USB en espace utilisateur |
| [libsoxr](https://sourceforge.net/projects/soxr/) | Conversion de fréquence d’échantillonnage |
| [Avahi](https://avahi.org/) | Découverte des services sur le réseau local |

L’auteur et une IA ont collaboré au diagnostic, à l’adaptation et au déploiement. La lecture, elle, a été vérifiée sur place. Merci aux mainteneurs de ces projets : c’est leur travail qui fait tourner l’ensemble.

### Licences

Le code source de libmaru et ses modifications sont sous **LGPL-2.1-or-later**, avec conservation des mentions d’origine. Les licences et mentions de copyright de Shairport Sync figurent dans `licenses/` et dans ses sources. **Aucune licence libre distincte n’a pour l’instant été accordée au nouveau lecteur, aux scripts et à la documentation de ce projet. La publication du code ne vaut pas autorisation illimitée.**

Le dépôt Git ne contient pas les bibliothèques construites. Toute future publication binaire devra fournir les licences des dépendances et les modalités d’accès à leurs sources correspondantes.

---

<div align="center">

**L’enceinte branchée au port USB a enfin son nom dans AirPlay.**

🎶 Un port qui s’ennuyait vient de trouver sa vocation.

</div>

<a name="experimental-release"></a>

## 📥 Paquet expérimental

Téléchargez `openwrt-usb-airplay-0.1.0-aarch64-musl.tar.gz` et `SHA256SUMS` depuis la [v0.1.0](https://github.com/seldoms/openwrt-usb-airplay/releases/tag/v0.1.0). Vérifiez le SHA-256 de l’archive d’installation avant de l’extraire. Sur un routeur répondant aux prérequis matériels et Avahi ci-dessus, lancez `sh install.sh`. Le script sauvegarde l’ancienne installation et conserve le nom de l’enceinte avant d’activer le service. `sh uninstall.sh` arrête et désactive le service, puis archive les fichiers sans détruire la configuration. Si AirPlay 2 tourne déjà, arrêtez d’abord `airplay-usb2` pour éviter un conflit d’accès à l’USB.

Ce **paquet expérimental AirPlay 1** cible le matériel testé. Il contient des bibliothèques dynamiques propres à l’application, leurs licences et la liste des versions des composants. `dependency-sources.tar.gz` contient les sources amont des bibliothèques fournies et les recettes d’empaquetage Alpine ; le code complet du projet se trouve dans l’archive source de la même version. Le paquet est joint à la publication GitHub **Releases** : pas d’APK/IPK OpenWrt natif ni de dépôt GitHub **Packages**. AirPlay 2 se compile toujours depuis les sources.
