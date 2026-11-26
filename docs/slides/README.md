# Soutenance : déroulé et supports

**Durée :** 20 minutes de présentation et de démonstration, puis 5 minutes de questions individuelles.
Le diaporama commun (17 diapositives) ne porte pas les noms des orateurs : c'est ce guide qui dit qui
présente quelle diapositive. Chaque fichier ci-dessous contient le texte à dire, le fil de la
démonstration et les questions probables avec leurs réponses.
**Le texte complet à dire, dans l'ordre et avec les enchaînements, est dans [discours.md](discours.md).**
Version PDF (déroulé, discours, puis fiches par orateur) : [guide-oral.pdf](guide-oral.pdf).

| Créneau | Contenu | Intervenant | Diapositives | Texte |
|---|---|---|---|---|
| 00:00-02:00 | Besoin, choix d'OpenSearch et de Fluent Bit, architecture | Précieux | 1 à 4 | [precieux-contexte-architecture.md](precieux-contexte-architecture.md) |
| 02:00-03:30 | Sécurisation et durcissement | Marlyse | 5 et 6 | [marlyse-securite.md](marlyse-securite.md) |
| 03:30-06:30 | Infrastructure cible, pipeline de collecte, défaut des doublons | Kenneth | 7 et 8 | [kenneth-infra-collecte.md](kenneth-infra-collecte.md) |
| 06:30-08:30 | Vue Exploitation | Jerry | 9 | [jerry-vue-exploitation.md](jerry-vue-exploitation.md) |
| 08:30-10:00 | Vue Direction et recherches sauvegardées | Klervie | 10 | [klervie-vue-direction.md](klervie-vue-direction.md) |
| 10:00-13:00 | Épreuve du feu : les cinq phases, chronologie | Gille-Christ | 11 et 12 | [gille-epreuve-du-feu.md](gille-epreuve-du-feu.md) |
| 13:00-18:00 | Alertes en direct, anti-bruit, protocole d'incident | Christ (et Gille-Christ) | 13 et 14 | [christ-alertes.md](christ-alertes.md) |
| 18:00-20:00 | Leçons, passage en production | Précieux | 15 et 16 | [precieux-contexte-architecture.md](precieux-contexte-architecture.md) |
| 20:00-25:00 | Questions individuelles | Tous | 17 | sections « Questions probables » de chaque fichier |

**Lancement du scénario à 06:30, au début de la Vue Exploitation.** Il faut environ 10 minutes entre le
lancement et la dernière alerte (INFRA-02), plus que les 8 minutes du créneau de l'Épreuve du feu. Lancé à
06:30 par Gille-Christ, sans interrompre l'orateur, il fait apparaître le DoS **en direct** pendant la partie
de Jerry ; INFRA-01, SEC-01 et SEC-02 arrivent pendant les parties de Jerry et de Klervie, INFRA-03 et
INFRA-02 pendant celle de Christ, avant la conclusion.

**Avant de monter sur l'estrade :** stack démarrée 15 minutes avant (`docker compose ps` : tout `healthy`),
Mailpit, Discord et les deux tableaux de bord ouverts (rafraîchissement à 5 secondes), Discord testé
(`alerting/scripts/test-webhook.sh`), vidéo de secours sur clé USB. **Une seule machine** lance le scénario,
**complet**, sans `--no-latency` (voir `attacker/EPREUVE_DU_FEU.md`), et au moins 10 minutes après
toute répétition (throttling des alertes).

**Répétition :** chacun lit aussi les « Questions probables » des autres fichiers : M. ODJO peut interroger
n'importe qui sur n'importe quelle partie.
