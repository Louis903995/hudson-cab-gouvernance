# Hudson Cab — gouvernance des données du personnel dans Snowflake

Hudson Cab Partners emploie des chauffeurs de taxi à New York ; leurs données sont gérées depuis Paris par Hudson Cab Europe, ce qui les place sous le RGPD (art. 3.1). Ce dépôt charge le fichier RH des chauffeurs et de leurs services dans Snowflake (`NYC_TAXI`), puis applique le contrat de gouvernance (`CONTRAT_GOUVERNANCE.md`) : catalogue et tags, masquage des colonnes personnelles, filtre des lignes par dépôt, purge à 5 ans, contrôles de qualité, tâches planifiées et audit.

Livrables documentaires : `docs/VEILLE.md` (veille réglementaire), `docs/REGISTRE.md` (inventaire et registre du traitement), `docs/ACCES.md` (carte des droits et cahier de tests).

## Données RH non publiées

Le `.gitignore` exclut `data/` et `*.csv` : un fichier du personnel (noms, e-mails, téléphones, dates de naissance) n'a rien à faire sur un dépôt public, même fictif, car un fichier publié reste dans l'historique Git même après suppression.

## Chargement

Scripts `snowflake/rh/chargement_rh_1_preparer.sql` et `chargement_rh_2_copier.sql`, avec le rôle des outils `TRANSFORMER` :

- **Format de fichier** (`CSV_RH`) : dit à Snowflake comment lire le fichier (CSV, séparateur, une ligne d'en-tête à sauter, guillemets).
- **Stage** (`RAW.RH_STAGE`) : l'espace de dépôt interne où l'on pose les deux CSV (depuis Snowsight) avant de les copier.
- **`COPY INTO`** : copie le fichier du stage dans la table `RAW` et ajoute le nom du fichier et l'heure de chargement. Il se souvient des fichiers déjà chargés : relancé, il ne charge rien de plus.
- **`PURGE = TRUE`** : retire le fichier du stage une fois copié. C'est la règle R3 : le fichier RH ne reste pas sur le stage (`LIST @NYC_TAXI.RAW.RH_STAGE;` ne renvoie rien).

## Gouvernance

### Écarts entre le contrat et les textes

Détail et sources dans `docs/VEILLE.md`, section 4. Nous appliquons le contrat ; nous signalons :

1. **R1 (5 ans après la fin du contrat)** : la durée correspond à celle du registre unique du personnel en droit français (code du travail, art. R. 1221-26), qui ne vise pas directement des contrats new-yorkais ; elle doit être justifiée par les obligations locales. Pendant ces 5 ans, un chauffeur parti reste dans la base active, avec les mêmes accès qu'un chauffeur en poste, alors que la CNIL demande un archivage intermédiaire séparé et restreint. Proposition : ne montrer aux responsables de dépôt et à l'analyste que les chauffeurs en poste, ou isoler les anciens dans une table réservée à `RH_PAIE`.
2. **R2 (Time Travel 1 jour) et Fail-safe** : après Time Travel, Snowflake garde les données 7 jours en Fail-safe, non lisibles par nous et non réductibles sur une table permanente. L'effacement réel intervient donc environ 8 jours après la purge. Alternative à étudier : tables transitoires (`TRANSIENT`, sans Fail-safe) pour `RAW`.
3. **Transfert hors UE** : dépend de la région du compte Snowflake (`SELECT CURRENT_REGION();`, à compléter dans la veille).

### Masquer ou supprimer : décisions colonne par colonne

**Choix : aucune colonne supprimée, toutes les colonnes personnelles sont masquées** par une politique attachée au tag `DONNEE_PERSONNELLE`. Valeur masquée : `'***MASQUE***'` pour un texte, `NULL` pour une date.

Raisons : `RH_PAIE` a besoin de toutes les colonnes, et une seule table sert tous les rôles ; le masquage par tag protège aussi toute colonne future qui portera le tag, sans toucher à la politique ; les fichiers SQL fournis restent inchangés. Alternative écartée : supprimer `email`, `birth_date` et `tlc_license_number` de `MARTS` et créer une table réservée à la paie ; plus sûr pour l'analyste (la donnée n'est pas là du tout), mais deux tables à maintenir et à purger.

| Colonne | Décision | Qui la voit en clair | Raison |
|---|---|---|---|
| `driver_id` | visible | tous | le contrat le veut visible : compter et joindre sans nommer (exception dans la politique) |
| `first_name`, `last_name` | masquer | `RH_PAIE`, `TRANSFORMER`, responsables de dépôt | paie et planning ; l'analyste ne doit nommer personne |
| `driver_name` (`MART_DRIVER_MONTHLY`) | masquer (tag `nom`) | mêmes rôles | calculée à partir du nom : même protection |
| `email` | masquer | `RH_PAIE`, `TRANSFORMER` | utile à la paie seulement |
| `phone` | masquer | `RH_PAIE`, `TRANSFORMER`, responsables de dépôt | joindre un chauffeur |
| `birth_date` | masquer ; 1er janvier de l'année pour `ANALYSTE` | `RH_PAIE`, `TRANSFORMER` | l'analyste n'a droit qu'à l'année |
| `tlc_license_number` | masquer | `RH_PAIE`, `TRANSFORMER` | public à New York, mais utile à la paie seulement |
| `depot`, `hire_date`, `end_date`, colonnes des services | non masquées | rôles qui voient la ligne | nécessaires au filtre par dépôt, à la purge et aux analyses ; protégées par le filtre de lignes |

Filtre par ligne : `GOUVERNANCE.ACCES_DEPOT` dit quel rôle voit quel dépôt (`'*'` = tous) ; un rôle absent de la table ne voit aucune ligne.

### Purge des services

**Oui, la purge touche aussi `RAW.DRIVER_SHIFTS`.** R1 s'applique partout où la donnée du chauffeur est copiée, et un service porte le `driver_id` d'une personne. Sans cela, les services d'un chauffeur purgé deviendraient orphelins et feraient échouer la règle bloquante `service_rattache`, qui arrêterait la reconstruction de `MARTS`. Au 2 décembre 2026, la purge supprime 46 chauffeurs (fin de contrat avant le 2 décembre 2021), qui n'ont aucun service dans le fichier ; `DIM_DRIVER` passe de 400 à 354 lignes.

### Règles de qualité retenues

| Règle | Seuil | Effet |
|---|---|---|
| `licence_unique` (fournie) | 0 | avertissement |
| `service_rattache` | 50 services | **bloquant** : `T_TABLES` ne reconstruit pas `MARTS` |
| `email_valide` | 0 | avertissement |
| `telephone_renseigne` | 5 % des chauffeurs en poste | avertissement |

Sur le fichier actuel, on attend 4 licences en double, 25 services orphelins (sous le seuil), 7 e-mails sans `@` et 12 chauffeurs en poste sans téléphone sur 290 (sous les 5 %, soit 14,5).

### Réponses aux questions « Pour vous guider »

- **Jour 1 — la licence TLC est publique, faut-il la montrer à tous ? Un chauffeur parti doit-il rester dans la même table ?** Non : publique ne veut pas dire nécessaire ; seule la paie en a besoin, elle est masquée pour les autres. Le chauffeur parti reste dans la même table jusqu'à la purge, c'est l'écart n° 1 ci-dessus.
- **Jour 2 — un dépôt ouvre à Staten Island ?** On ajoute une ligne dans `ACCES_DEPOT` (par exemple `('RESP_DEPOT_STATEN_ISLAND', 'Staten Island')`, après création du rôle). La politique ne change pas. Les rôles en `'*'` voient le nouveau dépôt sans rien faire.
- **Jour 3 — un nouveau fichier complet avec tous les chauffeurs depuis 2005 ?** La purge tourne chaque jour (`T_PURGE`), avant le contrôle et la reconstruction : les anciens chauffeurs sont supprimés au premier passage et n'arrivent pas dans `MARTS`. Mais ils transitent par `RAW` jusqu'à ce passage, puis restent 1 jour en Time Travel et 7 jours en Fail-safe. Mieux : filtrer au chargement (`COPY INTO` avec une clause sur `end_date`, ou demander aux RH un fichier sans eux), pour qu'ils n'entrent jamais dans l'entrepôt.

## Arborescence et ordre d'exécution

Chaque script commence par son `USE ROLE`. Ordre :

| Ordre | Script | Rôle | Ce qu'il fait |
|---|---|---|---|
| 1 | `snowflake/00_installation.sql` | `ACCOUNTADMIN` | warehouse, base, schémas, rôle `TRANSFORMER` |
| 2 | `snowflake/rh/chargement_rh_1_preparer.sql`, dépôt des CSV, `chargement_rh_2_copier.sql` | `TRANSFORMER` | format, stage, tables `RAW`, copie, stage vidé |
| 3 | `snowflake/rh/00_tables_rh.sql`, `staging/*.sql`, `marts/dim_depot.sql`, `marts/dim_driver.sql`, `marts/mart_driver_monthly.sql` | `TRANSFORMER` | tables de `MARTS`, vues de `STAGING`, remplissage |
| 4 | `snowflake/gouvernance/01_gouvernance.sql` | `ACCOUNTADMIN` puis `GOUVERNANCE` | rôle et schéma `GOUVERNANCE`, tags, `QUALITE_RESULTATS`, droits du rôle des outils |
| 5 | `snowflake/gouvernance/modele_catalogue_dim_depot.sql`, `snowflake/rh/catalogue/catalogue_*.sql` | `TRANSFORMER` | descriptions et tags des tables |
| 6 | `snowflake/gouvernance/02_roles_metier.sql` | `ACCOUNTADMIN` | rôles métier et droits de lecture |
| 7 | `snowflake/gouvernance/03_masquage.sql` | `GOUVERNANCE` | politique de masquage attachée au tag `DONNEE_PERSONNELLE` |
| 8 | `snowflake/gouvernance/04_acces_depot.sql` | `GOUVERNANCE` | `ACCES_DEPOT` et politique d'accès par ligne |
| 9 | `snowflake/gouvernance/05_tests_acces.sql` | chaque rôle | cahier de tests de `docs/ACCES.md` |
| 10 | `snowflake/rh/purge_rh.sql`, puis relancer `rh/marts/dim_driver.sql` et `mart_driver_monthly.sql` | `TRANSFORMER` | purge R1 (`RAW.DRIVERS` et `RAW.DRIVER_SHIFTS`), puis reconstruction de `MARTS` |
| 11 | `snowflake/rh/conservation_rh.sql` | `TRANSFORMER` | R2 : Time Travel à 1 jour |
| 12 | `snowflake/rh/controles/*.sql` | `TRANSFORMER` | règles de qualité, une par fichier |
| 13 | `snowflake/rh/catalogue/v_catalogue.sql` | `TRANSFORMER` | vue du catalogue sur `MARTS` |
| 14 | `snowflake/rh/taches_rh.sql` | `TRANSFORMER` | `T_PURGE` → `T_QUALITE` → `T_TABLES` |
| 15 | `snowflake/gouvernance/06_audit.sql` | `ACCOUNTADMIN` | qui a lu `DIM_DRIVER` cette semaine, avec quel rôle |
| 16 (bonus) | `snowflake/gouvernance/07_bonus_classification.sql` | `TRANSFORMER` | classification automatique de `RAW.DRIVERS` |

`05_tests_acces.sql` et `taches_rh.sql` s'exécutent bloc par bloc (chaque bloc change de rôle ou d'étape).

## Captures

Dans `docs/` :

- [x] tags d'une table dans Snowsight : `tags_dim_driver.png` ;
- [x] la même requête lue par deux rôles : `deux_roles_analyste.png` et `deux_roles_queens.png` ;
- [x] graphe des tâches avec une exécution réussie : `graphe_taches.png` ;
- [x] contenu de `QUALITE_RESULTATS` : `qualite_resultats.png` ;
- [ ] abonnement à l'outil de veille ;
- [x] onglet Lineage de `MART_DRIVER_MONTHLY` : `lineage_mart_driver_monthly.png` ;
- [ ] résultat de la requête d'audit.

Aucune capture ne montre une valeur personnelle en clair : le dépôt est public.

## État d'avancement

Exécuté dans Snowflake le 2 décembre 2026, avec les valeurs de contrôle obtenues :

| Étape | Résultat constaté |
|---|---|
| Installation, chargement (`COPY INTO`, `PURGE = TRUE`) | 400 chauffeurs, 25 951 services, stage vide (R3) |
| Tables fournies | 25 933 services en staging, 3 dépôts, 400 chauffeurs, 914 lignes mensuelles |
| Rôle `GOUVERNANCE`, tags, catalogue | 3 tags, 5 tables décrites et taguées |
| Rôles métier, masquage par tag, filtre par dépôt | analyste : tout masqué sauf l'année ; Queens : ses chauffeurs seulement ; paie : tout en clair |
| Purge R1 | 46 chauffeurs supprimés (0 service), 354 restants, MARTS reconstruit |
| Time Travel puis R2 | 400 lignes lues avant la purge ; rétention 1 jour sur les 4 tables RH |
| Vue `V_CATALOGUE` | lue par `ANALYSTE` : 3 tables, 24 colonnes |
| Tâches `T_PURGE` → `T_QUALITE` → `T_TABLES` | graphe réussi ; `QUALITE_RESULTATS` : licence_unique 4 ALERTE, email_valide 7 ALERTE, service_rattache 25 OK, telephone_renseigne 12 OK |

Non fait faute de temps :

- la preuve du blocage (seuil de `service_rattache` abaissé à 10 : `T_QUALITE` doit échouer et `T_TABLES` ne pas partir), procédure écrite dans `snowflake/rh/taches_rh.sql`, bloc 4 ;
- l'audit (`snowflake/gouvernance/06_audit.sql`, écrit mais non exécuté : `ACCESS_HISTORY` a jusqu'à 3 h de retard) ;
- l'abonnement réel à la veille, la région du compte dans `VEILLE.md` et `REGISTRE.md` ;
- les tests du cahier marqués « non exécuté » dans `docs/ACCES.md` ;
- le bonus de classification (`snowflake/gouvernance/07_bonus_classification.sql`, écrit, non exécuté).
