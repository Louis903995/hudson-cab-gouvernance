# Les accès — carte des droits et cahier de tests

- **Partie 1, jours 1 et 2** : la carte des droits, complétée au fur et à mesure que vous créez rôles et objets ;
- **Partie 2, jour 2** : le cahier de tests, « attendu » écrit avant les politiques, « obtenu » après.

Rôles : `TRANSFORMER` (outils), `GOUVERNANCE`, `ANALYSTE`, `RH_PAIE`, `RESP_DEPOT_QUEENS`, `RESP_DEPOT_BRONX`. Warehouse : `NYC_TAXI_WH`.

---

## Partie 1 — Carte des droits

Dans Snowflake, faire une action demande d'être propriétaire de l'objet ou d'avoir reçu un privilège précis. À vérifier avec `SHOW GRANTS TO ROLE …`.

### Qui possède quoi

Le propriétaire d'un objet est le rôle qui l'a créé.

| Objet | Propriétaire |
|---|---|
| Tables de `RAW` et de `MARTS` | le rôle des outils (`TRANSFORMER`) |
| Schéma `GOUVERNANCE` | `GOUVERNANCE` (créé par `ACCOUNTADMIN`, propriété transférée) |
| Tags | `GOUVERNANCE` |
| Politiques de masquage | `GOUVERNANCE` |
| Politique d'accès par ligne | `GOUVERNANCE` |
| Table `ACCES_DEPOT` | `GOUVERNANCE` |
| Table `QUALITE_RESULTATS` | `GOUVERNANCE` |
| Vue `V_CATALOGUE` | `TRANSFORMER` (droit `CREATE VIEW` sur le schéma) |
| Tâches `T_PURGE`, `T_QUALITE`, `T_TABLES` | `TRANSFORMER` |

### Qui fait quoi, avec quel droit

| Action | Rôle qui la fait | Privilège nécessaire | Accordé par |
|---|---|---|---|
| Créer un tag | `GOUVERNANCE` | `CREATE TAG` sur le schéma, ou en être propriétaire | `ACCOUNTADMIN` |
| Poser un tag sur une colonne de `DIM_DRIVER` | `TRANSFORMER` | propriétaire de la table + `APPLY` sur le tag | `GOUVERNANCE` (`APPLY` sur les 3 tags) |
| Créer une politique de masquage | `GOUVERNANCE` | propriétaire du schéma `GOUVERNANCE` | `ACCOUNTADMIN` (propriété du schéma) |
| Attacher une politique de masquage à un tag | `GOUVERNANCE` | `APPLY MASKING POLICY` sur le compte (+ propriétaire du tag) | `ACCOUNTADMIN` |
| Ajouter une politique d'accès par ligne à une table | `GOUVERNANCE` | `APPLY ROW ACCESS POLICY` sur le compte ; `USAGE` sur la base et le schéma `MARTS` pour trouver la table | `ACCOUNTADMIN` |
| Modifier `ACCES_DEPOT` (ajouter un dépôt) | `GOUVERNANCE` | propriétaire de la table | — |
| Écrire une ligne dans `QUALITE_RESULTATS` | `TRANSFORMER` (tâche `T_QUALITE`) | `USAGE` sur le schéma `GOUVERNANCE` + `INSERT` (et `SELECT`) sur la table | `GOUVERNANCE` |
| Créer `V_CATALOGUE` | `TRANSFORMER` | `CREATE VIEW` sur le schéma `GOUVERNANCE` | `GOUVERNANCE` |
| Exécuter les tâches planifiées | `TRANSFORMER` | `EXECUTE TASK` sur le compte | `ACCOUNTADMIN` |
| Lire `DIM_DRIVER` | `RH_PAIE`, `RESP_DEPOT_QUEENS`, `RESP_DEPOT_BRONX`, `ANALYSTE` | `USAGE` sur la base `NYC_TAXI` et le schéma `MARTS` + `SELECT` sur la table (`ANALYSTE` : sur toutes les tables et les tables futures de `MARTS`) | `ACCOUNTADMIN` |
| Lire `DIM_DEPOT`, `MART_DRIVER_MONTHLY` | rôles métier | `SELECT` sur chaque table | `ACCOUNTADMIN` |
| Lire `V_CATALOGUE` | rôles métier | `USAGE` sur le schéma `GOUVERNANCE` + `SELECT ON FUTURE VIEWS` dans ce schéma | `ACCOUNTADMIN` (droit sur objets futurs) |
| Exécuter une requête | chaque rôle | `USAGE` sur le warehouse `NYC_TAXI_WH` | `ACCOUNTADMIN` |

`GOUVERNANCE` a aussi `USAGE` sur la base, le warehouse et les schémas `RAW` et `MARTS`, mais aucun `SELECT` : il voit les tables, il ne les lit pas.

### Ce que cette carte permet à un rôle de défaire

| Rôle | Ce qu'il peut défaire | Acceptable ? Qui surveille |
|---|---|---|
| `TRANSFORMER` | Retirer un tag d'une colonne (`UNSET TAG`) : la colonne n'est plus masquée pour personne. Créer dans `MARTS` une nouvelle table copiée de `DIM_DRIVER` : elle est en clair (il lit en clair), sans tag, et `ANALYSTE` la lit grâce au droit sur les tables futures. | Nécessaire au pipeline, donc accepté. Surveillé par l'audit (`QUERY_HISTORY` filtré sur `UNSET TAG` et `CREATE TABLE`) et par `V_CATALOGUE` (colonne personnelle sans tag). |
| `GOUVERNANCE` | Détacher une politique, changer son corps (`ALTER MASKING POLICY … SET BODY`), ajouter une ligne `'*'` dans `ACCES_DEPOT` : il peut tout démasquer pour un autre rôle, mais pas pour lui-même (il n'a pas `SELECT`). | Accepté : c'est son rôle. Surveillé par `ACCOUNTADMIN` (`POLICY_REFERENCES`, historique des requêtes de `GOUVERNANCE`). Les scripts versionnés dans Git servent de référence. |
| `ACCOUNTADMIN` | Tout : se donner n'importe quel rôle, transférer la propriété des politiques. | Accepté pour un administrateur, réservé à très peu de personnes. Ses actions restent dans `ACCOUNT_USAGE`. |

---

## Partie 2 — Cahier de tests

**Valeur masquée** : texte → `'***MASQUE***'` ; date → `NULL` (une politique renvoie le type reçu). Exception : `ANALYSTE` lit `birth_date` ramenée au 1er janvier de l'année. `driver_id` n'est jamais masqué.

Avant chaque test : `USE ROLE <rôle>; USE SECONDARY ROLES NONE; USE WAREHOUSE NYC_TAXI_WH;`

Les volumes attendus sont calculés sur `data/drivers.csv` et `data/driver_shifts.csv` (dépôts normalisés par `INITCAP(TRIM(depot))`, services dédoublonnés) : **avant purge** / **après purge** (au 2 décembre 2026, 46 chauffeurs ont `end_date` antérieure au 2 décembre 2021 ; ils n'ont aucun service dans le fichier).

### Lignes visibles

| N° | Rôle | Requête | Attendu | Obtenu | Vert ? |
|---|---|---|---|---|---|
| 1 | `RH_PAIE` | `SELECT COUNT(*) FROM NYC_TAXI.MARTS.DIM_DRIVER` | 400 / 354 | non exécuté | — |
| 2 | `RESP_DEPOT_QUEENS` | la même | 161 / 143 | non exécuté | — |
| 3 | `RESP_DEPOT_QUEENS` | `SELECT DISTINCT depot FROM NYC_TAXI.MARTS.DIM_DRIVER` | une ligne : `Queens` | uniquement `Queens` (capture `deux_roles_queens.png`) | ✅ |
| 4 | `RESP_DEPOT_BRONX` | `SELECT COUNT(*) FROM NYC_TAXI.MARTS.MART_DRIVER_MONTHLY` | 290 / 290 | non exécuté | — |
| 5 | `ANALYSTE` | `SELECT COUNT(*) FROM NYC_TAXI.MARTS.DIM_DRIVER` | 400 / 354 | non exécuté | — |
| 6 | `GOUVERNANCE` | la même | erreur `Object does not exist or not authorized` (pas de `SELECT`) | non exécuté | — |
| 7 | `ACCOUNTADMIN` | la même | 0 ligne, ou refusé selon la hiérarchie : à constater (voir note) | non exécuté | — |
| 8 | `RH_PAIE` | `SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVER_SHIFTS` | erreur `not authorized` (les métiers ne lisent que `MARTS`) | non exécuté | — |
| 9 | `ANALYSTE` | `SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVERS` | erreur `not authorized` | non exécuté | — |
| 9 bis | `ACCOUNTADMIN` | `SELECT first_name, email FROM NYC_TAXI.RAW.DRIVERS LIMIT 3` | 3 lignes, `***MASQUE***` dans les deux colonnes (pas de filtre par ligne sur `RAW`) | non exécuté | — |

Note sur le test 7 : `00_installation.sql` rattache `TRANSFORMER` à `SYSADMIN`, et `ACCOUNTADMIN` hérite de `SYSADMIN`. `ACCOUNTADMIN` a donc `SELECT` sur `DIM_DRIVER` par héritage : la requête passe, mais la politique d'accès par ligne regarde le rôle courant (`CURRENT_ROLE()`), absent de `ACCES_DEPOT`, d'où **0 ligne**. Si `TRANSFORMER` n'était pas sous `SYSADMIN`, le résultat serait un refus. Une politique ne regarde pas la puissance du rôle.

### Valeurs visibles

Constaté le 2 décembre 2026 pour `ANALYSTE` (capture `deux_roles_analyste.png` : nom, e-mail, téléphone `***MASQUE***`, naissance `AAAA-01-01`, tous les dépôts) et `RESP_DEPOT_QUEENS` (capture `deux_roles_queens.png` : e-mail et licence `***MASQUE***`, naissance `NULL`, Queens seulement). ✅

Pour le chauffeur `D0003` (dépôt de Queens, en poste). « en clair » = la vraie valeur du fichier, non recopiée ici (dépôt public).

| Colonne | `RH_PAIE` | `RESP_DEPOT_QUEENS` | `RESP_DEPOT_BRONX` | `ANALYSTE` |
|---|---|---|---|---|
| `driver_id` | `D0003` | `D0003` | ligne invisible | `D0003` |
| nom et prénom | en clair | en clair | ligne invisible | `***MASQUE***` |
| e-mail | en clair | `***MASQUE***` | ligne invisible | `***MASQUE***` |
| téléphone | en clair | en clair | ligne invisible | `***MASQUE***` |
| date de naissance | en clair | `NULL` | ligne invisible | 1er janvier de l'année de naissance (`AAAA-01-01`) |
| numéro de licence | en clair | `***MASQUE***` | ligne invisible | `***MASQUE***` |
| `driver_name` dans `MART_DRIVER_MONTHLY` | en clair | en clair | ligne invisible | `***MASQUE***` |

### Le pipeline fonctionne toujours

| N° | Vérification | Attendu | Obtenu | Vert ? |
|---|---|---|---|---|
| 10 | Avec le rôle des outils, après avoir relancé les fichiers SQL : nombre de lignes de `DIM_DRIVER` | 400 / 354 | 400 avant purge, 354 après | ✅ |
| 11 | Avec `RH_PAIE` : l'e-mail de `D0003` est toujours une vraie adresse | contient `@`, différent de `***MASQUE***` | vraies adresses lues (non recopiées, dépôt public) | ✅ |
| 12 | Les politiques sont toujours attachées après la relance (requête de la section 7 du contrat) | la politique de masquage (via le tag `DONNEE_PERSONNELLE`) sur chaque colonne taguée, et la politique d'accès par ligne | non exécuté | — |

### Tests ajoutés

| N° | Rôle | Vérification | Attendu | Obtenu | Vert ? |
|---|---|---|---|---|---|
| 13 | `RESP_DEPOT_QUEENS` | `SELECT COUNT(*) FROM NYC_TAXI.MARTS.MART_DRIVER_MONTHLY` | 365 / 365 | non exécuté | — |
| 14 | `ANALYSTE` | la même | 914 / 914 | non exécuté | — |
| 15 | `RESP_DEPOT_QUEENS` | `SELECT COUNT(*) FROM NYC_TAXI.MARTS.DIM_DRIVER WHERE depot = 'Bronx'` | 0 | non exécuté | — |
| 16 | `ANALYSTE` | `SELECT COUNT(*) FROM NYC_TAXI.MARTS.DIM_DRIVER WHERE DAYOFYEAR(birth_date) <> 1` | 0 | non exécuté | — |
| 17 | `TRANSFORMER` | `SELECT COUNT(*) FROM NYC_TAXI.MARTS.MART_DRIVER_MONTHLY WHERE driver_name IS NULL` | 25 (les 25 services de chauffeurs inconnus), pas 914 : le rôle des outils voit bien `DIM_DRIVER` | non exécuté | — |
| 18 | `RESP_DEPOT_BRONX` | `SELECT COUNT(*) FROM NYC_TAXI.MARTS.DIM_DEPOT` | 3 (référentiel sans filtre) | non exécuté | — |
| 19 | `ANALYSTE` | `SELECT COUNT(DISTINCT table_name) FROM NYC_TAXI.GOUVERNANCE.V_CATALOGUE` | 3 | 3 (DIM_DEPOT 4 colonnes, DIM_DRIVER 12 dont 7 personnelles, MART_DRIVER_MONTHLY 8 dont 2) | ✅ |
| 20 | `GOUVERNANCE` | `SELECT * FROM NYC_TAXI.GOUVERNANCE.ACCES_DEPOT` | 5 lignes : `RH_PAIE` `*`, `ANALYSTE` `*`, `TRANSFORMER` `*`, `RESP_DEPOT_QUEENS` `Queens`, `RESP_DEPOT_BRONX` `Bronx` | non exécuté | — |
| 21 | `RESP_DEPOT_QUEENS` avec `USE SECONDARY ROLES ALL` | test 2 | à constater : les politiques ne regardent que le rôle principal, mais les droits de lecture s'additionnent | non exécuté | — |
| 22 | `TRANSFORMER` | après purge : `SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVERS WHERE end_date < DATEADD(year, -5, CURRENT_DATE())` | 0 | 0 (354 chauffeurs restants) | ✅ |
