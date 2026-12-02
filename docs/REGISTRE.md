# Registre du traitement — données du personnel

Il se remplit en deux temps :

- **Partie 1, jour 1** : l'inventaire des données personnelles des deux fichiers, avant tout chargement ;
- **Partie 2, jour 3** : la fiche de registre, qui s'appuie sur l'inventaire et sur ce que vous avez construit.

Les exemples de valeurs sont inventés au format du fichier : aucune valeur réelle du fichier RH n'est recopiée ici (le dépôt est public).

---

## Partie 1 — Inventaire des données personnelles (jour 1)

Une donnée personnelle est une information qui se rapporte à une personne identifiée ou identifiable. Trois cas à distinguer :

- **identifiant direct** : la colonne suffit à désigner la personne (un nom, un e-mail) ;
- **identifiant indirect** : la colonne ne suffit pas seule, mais permet d'identifier quelqu'un une fois combinée à d'autres (une date de naissance et un dépôt) ;
- **pas une donnée personnelle** : la colonne ne dit rien d'une personne.

### `drivers.csv` : les colonnes

| Colonne | Exemple de valeur | Donnée personnelle ? (direct, indirect, non) | Valeur du tag `DONNEE_PERSONNELLE` | Qui en a besoin, et pour quoi faire |
|---|---|---|---|---|
| `driver_id` | `D0042` | indirect : pseudonyme, identifie via `DIM_DRIVER` | `identifiant_interne` (visible de tous, exception du contrat) | tous : compter et joindre sans nommer |
| `first_name` | `Jean` | direct, combiné au nom ; indirect seul | `nom` | `RH_PAIE` (paie), responsables de dépôt (planning) |
| `last_name` | `Martin` | direct | `nom` | `RH_PAIE`, responsables de dépôt |
| `email` | `jean.martin@exemple.example` | direct | `email` | `RH_PAIE` (bulletins, contact administratif) |
| `phone` | `+1 (917) 555-0000` | direct | `telephone` | `RH_PAIE`, responsables de dépôt (joindre un chauffeur) |
| `birth_date` | `1980-01-15` | indirect (combinée au dépôt, presque unique) | `date_naissance` | `RH_PAIE` ; `ANALYSTE` : l'année seulement (pyramide des âges) |
| `tlc_license_number` | `5000000` | direct : numéro officiel unique, public à New York | `identifiant_officiel` | `RH_PAIE` (dossier administratif, contrôle TLC) |
| `depot` | `Queens` | indirect (combiné à d'autres colonnes) | aucun (pas de valeur prévue au contrat) | tous : filtre par dépôt, analyses |
| `hire_date` | `2015-03-01` | indirect | aucun | `RH_PAIE`, `ANALYSTE` (ancienneté) |
| `end_date` | `2020-06-30` ou vide | indirect | aucun | `TRANSFORMER` (purge R1), `RH_PAIE`, `ANALYSTE` (départs) |

### `driver_shifts.csv` : les colonnes

| Colonne | Exemple de valeur | Donnée personnelle ? (direct, indirect, non) | Valeur du tag `DONNEE_PERSONNELLE` | Qui en a besoin, et pour quoi faire |
|---|---|---|---|---|
| `shift_id` | `S000123` | indirect : rattaché à un chauffeur par `driver_id` | aucun | `TRANSFORMER` (dédoublonnage, qualité) |
| `driver_id` | `D0042` | indirect : pseudonyme | `identifiant_interne` | tous : joindre à `DIM_DRIVER` |
| `shift_date` | `2025-02-10` | indirect : activité d'une personne | aucun | `RH_PAIE` (paie), `ANALYSTE`, responsables de dépôt |
| `depot` | `Bronx` | indirect | aucun | filtre par dépôt |
| `start_hour` | `19` | indirect | aucun | responsables de dépôt (planning), `ANALYSTE` |
| `hours_worked` | `7.6` | indirect : temps de travail d'une personne | aucun | `RH_PAIE` (paie), `ANALYSTE` |
| `trips_count` | `20` | indirect : performance d'une personne | aucun | `ANALYSTE`, responsables de dépôt |
| `revenue_usd` | `525.58` | indirect : recette d'une personne | aucun | `RH_PAIE`, `ANALYSTE` |

Colonnes techniques ajoutées au chargement (`_source_file`, `_loaded_at`) : pas des données personnelles.

### Où cette donnée est-elle copiée ?

`STAGING` contient des vues : elles ne stockent rien, mais exposent les colonnes de `RAW` (et leur masquage). Toutes les tables gardent aussi une copie des lignes supprimées 1 jour (Time Travel) puis 7 jours (Fail-safe).

| Colonne d'origine | Table ou vue | Colonne | Sous quelle forme |
|---|---|---|---|
| `driver_id` | `RAW.DRIVERS`, `RAW.DRIVER_SHIFTS`, `STAGING.STG_RH__DRIVERS`, `STAGING.STG_RH__DRIVER_SHIFTS`, `MARTS.DIM_DRIVER`, `MARTS.MART_DRIVER_MONTHLY` | `driver_id` | identique |
| `first_name`, `last_name` | `RAW.DRIVERS`, `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `first_name`, `last_name` | identique |
| `first_name`, `last_name` | `MARTS.MART_DRIVER_MONTHLY` | `driver_name` | **calculée** : `first_name || ' ' || last_name` |
| `email` | `RAW.DRIVERS` ; `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `email` | identique dans `RAW` ; en minuscules, sans espaces ensuite |
| `phone` | `RAW.DRIVERS` ; `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `phone` | identique ; vide remplacé par `NULL` ensuite |
| `birth_date` | `RAW.DRIVERS`, `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `birth_date` | identique |
| `tlc_license_number` | `RAW.DRIVERS`, `STAGING.STG_RH__DRIVERS`, `MARTS.DIM_DRIVER` | `tlc_license_number` | identique |
| `hire_date`, `end_date` | `MARTS.DIM_DRIVER` | `is_active`, `tenure_years` | **calculées** : en poste ou non, ancienneté en années |
| colonnes des services | `MARTS.MART_DRIVER_MONTHLY` | `nb_shifts`, `hours_worked`, `trips_count`, `revenue_usd` | agrégées par chauffeur et par mois : toujours personnelles (rattachées à `driver_id`) |

### Ce qui a surpris

- `driver_name` dans `MART_DRIVER_MONTHLY` recopie le nom sous une autre forme : il doit porter le tag `nom`, sinon il échappe au masquage.
- Le fichier contient des chauffeurs partis depuis 2012 : 46 ont quitté l'entreprise il y a plus de 5 ans et n'auraient pas dû être transmis (R1).
- Le fichier est sale : dépôts mal écrits (`queens`, `BRONX ` avec espace), 4 numéros de licence en double, 7 e-mails sans `@`, 12 chauffeurs en poste sans téléphone, 25 services rattachés à un chauffeur inconnu. L'e-mail et la date de naissance complète ne servent qu'à la paie.

---

## Partie 2 — Fiche de registre (jour 3)

Le registre des activités de traitement (RGPD, art. 30) décrit ce qu'une organisation fait des données personnelles qu'elle détient. Cette fiche en est une version réduite, limitée à ce qu'un Data Engineer peut renseigner et prouver.

### Le traitement

| Rubrique | Réponse |
|---|---|
| Nom du traitement | Gestion et pilotage de l'activité des chauffeurs (entrepôt `NYC_TAXI`, domaine RH) |
| Finalité : à quoi servent ces données | Payer les chauffeurs (paie), organiser les services par dépôt, analyser l'activité de façon agrégée |
| Base légale | Exécution du contrat de travail (art. 6.1.b) pour la paie et l'organisation ; intérêt légitime (art. 6.1.f) pour l'analyse agrégée. À valider par le DPO (voir `VEILLE.md`, section 5) |
| Personnes concernées | Les chauffeurs employés à New York, en poste ou partis depuis moins de 5 ans |
| Service responsable des données | Hudson Cab Europe (Paris), responsable du traitement ; Snowflake, sous-traitant (hébergement). Région du compte : à compléter (`SELECT CURRENT_REGION();`) |

### Les données

| Catégorie de données | Colonnes concernées | Tables où elles se trouvent |
|---|---|---|
| Identité | `driver_id`, `first_name`, `last_name`, `driver_name`, `birth_date`, `tlc_license_number` | `RAW.DRIVERS`, `MARTS.DIM_DRIVER` ; `driver_name` dans `MARTS.MART_DRIVER_MONTHLY` |
| Coordonnées | `email`, `phone` | `RAW.DRIVERS`, `MARTS.DIM_DRIVER` |
| Vie professionnelle | `depot`, `hire_date`, `end_date`, `is_active`, `tenure_years` ; services : `shift_date`, `start_hour`, `hours_worked`, `trips_count`, `revenue_usd` | `RAW.DRIVERS`, `RAW.DRIVER_SHIFTS`, `MARTS.DIM_DRIVER`, `MARTS.MART_DRIVER_MONTHLY` |

Aucune donnée sensible au sens de l'art. 9 (santé, opinions…).

### Qui y accède

| Rôle | Ce qu'il voit | Pourquoi il en a besoin | Preuve (requête ou test) |
|---|---|---|---|
| `RH_PAIE` | tous les dépôts, tout en clair, dans `MARTS` | payer les chauffeurs | `ACCES.md`, tests 1, 11 |
| `RESP_DEPOT_QUEENS` | son dépôt seulement ; nom, prénom, téléphone en clair ; e-mail, naissance, licence masqués | organiser les services de Queens | `ACCES.md`, tests 2, 3 et tableau des valeurs |
| `RESP_DEPOT_BRONX` | son dépôt seulement ; mêmes colonnes en clair | organiser les services du Bronx | `ACCES.md`, test 4 |
| `ANALYSTE` | tous les dépôts ; année de naissance seulement ; le reste des colonnes personnelles masqué | analyses agrégées | `ACCES.md`, test 5 |
| `TRANSFORMER` | tout, en clair, y compris `RAW` | charger, purger, reconstruire `MARTS` | `ACCES.md`, test 10 |
| `GOUVERNANCE` | rien (pas de `SELECT`) | écrit les tags et politiques | `ACCES.md`, test 6 |
| `ACCOUNTADMIN`, `SYSADMIN` | `RAW` par héritage, colonnes personnelles masquées ; aucune ligne de `MARTS` | administration | `ACCES.md`, tests 7 et 9 bis |

### Combien de temps

| Règle | Comment elle est appliquée | Preuve |
|---|---|---|
| R1 : suppression 5 ans après la fin du contrat | Purge quotidienne par la tâche `T_PURGE` : `DELETE` dans `RAW.DRIVERS` des chauffeurs dont `end_date` < aujourd'hui − 5 ans, et de leurs services dans `RAW.DRIVER_SHIFTS` ; `T_TABLES` reconstruit ensuite `MARTS` sans eux. Au 2 décembre 2026 : 46 chauffeurs purgés, 400 → 354 dans `DIM_DRIVER` (aucun service associé dans le fichier). | `snowflake/rh/purge_rh.sql`, `snowflake/rh/taches_rh.sql` ; `SELECT COUNT(*) FROM RAW.DRIVERS WHERE end_date < DATEADD(year, -5, CURRENT_DATE());` → 0 |
| R2 : pas de restauration au-delà de 1 jour | `DATA_RETENTION_TIME_IN_DAYS = 1` sur `RAW.DRIVERS`, `RAW.DRIVER_SHIFTS`, `MARTS.DIM_DRIVER`, `MARTS.MART_DRIVER_MONTHLY` | `snowflake/rh/conservation_rh.sql` ; `SHOW TABLES` (colonne `retention_time`) |
| R3 : pas de fichier sur le stage | `COPY INTO … PURGE = TRUE` | `snowflake/rh/chargement_rh_2_copier.sql` ; `LIST @NYC_TAXI.RAW.RH_STAGE;` → aucun fichier |

Délai réel entre l'exécution de la purge et la disparition définitive d'une donnée dans Snowflake, en tenant compte de Time Travel et de Fail-safe : **8 jours** (1 jour de Time Travel, lisible par le propriétaire, puis 7 jours de Fail-safe, accessible seulement au support Snowflake ; non réductible sur une table permanente). S'y ajoute au plus 1 jour d'attente entre deux exécutions de la purge.

### Comment on le contrôle

| Question | Réponse | Preuve |
|---|---|---|
| Peut-on dire qui a lu ces données la semaine dernière ? | Oui : `ACCESS_HISTORY` (objets et colonnes lus) joint à `QUERY_HISTORY` (rôle) sur `query_id`, avec jusqu'à 3 h de retard | `snowflake/gouvernance/06_audit.sql`, capture `docs/capture_audit.png` |
| Sait-on quand une donnée est fausse ? | Oui, pour les règles mesurées chaque jour (`licence_unique`, `email_valide`, `telephone_renseigne`, `service_rattache` bloquante) : une ligne par règle et par exécution dans `QUALITE_RESULTATS` | `snowflake/rh/controles/`, `SELECT * FROM NYC_TAXI.GOUVERNANCE.QUALITE_RESULTATS ORDER BY mesure_le DESC;` |
| Que se passe-t-il si le rôle des outils est compromis ? | `TRANSFORMER` lit tout en clair, possède les tables et peut retirer un tag (il a `APPLY` sur les tags) : il peut tout lire et tout supprimer. Seul l'audit le détecte, après coup. | `SHOW GRANTS TO ROLE TRANSFORMER;` |

### Limites connues

- Les chauffeurs partis restent jusqu'à 5 ans dans la base active, avec les mêmes accès que les chauffeurs en poste : pas d'archivage intermédiaire séparé.
- Fail-safe garde les données supprimées 7 jours, hors de notre contrôle.
- Le rôle des outils est un point unique de défaillance ; l'audit constate, il n'empêche pas. Le fichier source reste chez les RH et sur les postes : hors périmètre.
