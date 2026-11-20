# Routes à confirmer avec CHETANGNI Kenneth

**Demandeur : GANSE Gille-Christ** · À valider avant J3 (intégration du scénario).

`traffic.sh` et `scenario.sh` détectent automatiquement les routes disponibles (un 404
désactive la famille de requêtes correspondante), mais les alertes SEC-01 et SEC-02
nécessitent les routes ci-dessous pour fonctionner.

| Route | Méthode | Utilisée par | Attendu | Remarque |
|---|---|---|---|---|
| `/health` | GET | Phase 0, traffic.sh | 200 `OK` | Déjà en place dans Nginx |
| `/` et `/index.html` | GET | Trafic normal, DoS | 200 | Déjà en place |
| `/products?search=test` | GET | Trafic normal, DoS, **SQLi** | 200 + JSON produits | Doit interroger PostgreSQL pour que le log applicatif existe |
| `/products?search=' OR 1=1--` | GET | **SEC-01** | 200 ou 400/500, **mais loggé** | Le statut importe peu : c'est la présence du motif dans `uri` qui compte |
| `/login` | POST JSON `{"username":"...","password":"..."}` | Trafic normal, **brute-force** | **401** si identifiants invalides | Indispensable pour SEC-02 (> 401 / IP / 1 min) |

Questions pour Kenneth :

1. Le corps de `/login` est-il bien JSON avec les clés `username` et `password` ?
   (Si ce sont `email` / `pass`, je modifie `scenario.sh` et `traffic.sh`.)
2. Le paramètre de recherche s'appelle-t-il bien `search` ?
3. L'URI est-elle conservée en clair dans les logs Nginx (`$request_uri`) ou décodée
   par Fluent Bit ? Le scénario envoie des motifs encodés (`%27%20OR%201=1--`) et une
   requête avec espace littéral via `--request-target` pour couvrir les deux cas.
4. Le champ `real_ip_header X-Forwarded-For` est-il configuré avec un `set_real_ip_from`
   adapté ? Sans cela, la carte GeoIP affichera l'IP du conteneur attaquant.
5. Faut-il une route `/admin` pour le trafic normal ? (Non utilisée pour l'instant.)

Réponse attendue : confirmation ou correction de ces cinq points, puis je fige les scripts.
