# Soutenance : déroulé et supports

**Durée :** 20 minutes de présentation et de démonstration, puis 5 minutes de questions individuelles.
Chaque fichier ci-dessous contient les slides d'un membre (une idée, une capture, un chiffre par slide),
le texte à dire, le fil de la démonstration et les questions probables avec leurs réponses.

| Créneau | Contenu | Intervenant | Support |
|---|---|---|---|
| 00:00-02:00 | Besoin, choix d'OpenSearch et de Fluent Bit, architecture | Précieux | [precieux-contexte-architecture.md](precieux-contexte-architecture.md) (slides 1 à 3) |
| 02:00-03:30 | Sécurisation et durcissement | Marlyse | [marlyse-securite.md](marlyse-securite.md) |
| 03:30-05:00 | Infrastructure cible | Kenneth | [kenneth-infra-collecte.md](kenneth-infra-collecte.md) (slide 1) |
| 05:00-06:30 | Pipeline de collecte, défaut des doublons | Kenneth | [kenneth-infra-collecte.md](kenneth-infra-collecte.md) (slides 2 et 3) |
| 06:30-08:30 | Vue Exploitation | Jerry | [jerry-vue-exploitation.md](jerry-vue-exploitation.md) |
| 08:30-10:00 | Vue Direction et recherches sauvegardées | Klervie | [klervie-vue-direction.md](klervie-vue-direction.md) |
| 10:00-13:00 | Épreuve du feu : scénario, chronologie, leçons | Gille-Christ | [gille-epreuve-du-feu.md](gille-epreuve-du-feu.md) |
| 13:00-18:00 | Alertes en direct, anti-bruit, protocole d'incident | Christ (et Gille-Christ) | [christ-alertes.md](christ-alertes.md) |
| 18:00-20:00 | Conclusion et recommandations | Précieux | [precieux-contexte-architecture.md](precieux-contexte-architecture.md) (slide 4) |
| 20:00-25:00 | Questions individuelles | Tous | sections « Questions probables » de chaque fichier |

**Avant de monter sur l'estrade :** stack démarrée 15 minutes avant (`docker compose ps` : tout `healthy`),
Mailpit, Discord et les deux tableaux de bord ouverts, Discord testé (`alerting/scripts/test-webhook.sh`),
vidéo de secours prête. Le scénario se lance **complet**, sans `--no-latency` (voir `attacker/EPREUVE_DU_FEU.md`).

**Répétition :** chacun lit aussi les « Questions probables » des autres fichiers : M. ODJO peut interroger
n'importe qui sur n'importe quelle partie.
