# Note de veille réglementaire — données du personnel de Hudson Cab Partners

Le traitement : les données de chauffeurs employés à New York, gérées depuis Paris par Hudson Cab Europe, à qui le groupe a confié leur gestion.

Textes consultés le 2 décembre 2026. Abréviations : **RGPD** = règlement (UE) 2016/679 ([EUR-Lex](https://eur-lex.europa.eu/legal-content/FR/TXT/?uri=CELEX:32016R0679)) ; **CEPD** = Comité européen de la protection des données (EDPB en anglais).

## 1. Le droit applicable

| Question | Réponse | Source (texte et article) |
|---|---|---|
| Le RGPD s'applique-t-il à ce traitement ? | **Oui**, par l'article 3.1. L'article 3.2 ne joue pas : il vise les entreprises sans établissement dans l'UE qui ciblent des personnes dans l'UE, ce qui n'est pas le cas. | RGPD art. 3.1 et 3.2 ; CEPD, lignes directrices 3/2018 sur le champ d'application territorial (v2.1, 12 novembre 2019), partie sur l'article 3.1 |
| Pourquoi, alors que les chauffeurs ne sont pas en Europe ? | L'article 3.1 regarde l'entreprise, pas les personnes : le traitement a lieu « dans le cadre des activités d'un établissement » dans l'UE (l'équipe de Hudson Cab Europe à Paris), « que le traitement ait lieu ou non dans l'Union ». La nationalité ou la résidence des chauffeurs est indifférente. | RGPD art. 3.1 ; considérant 22 |
| Qui est responsable du traitement ? Qui est sous-traitant ? | **Responsable** : Hudson Cab Europe, qui décide des finalités et des moyens (quelles données, quels accès, quelles durées). **Sous-traitant** : Snowflake, qui héberge et exécute sur instruction, sans décider des finalités ; un contrat conforme à l'art. 28 doit les lier (accord de traitement des données de Snowflake). Le contrat de gouvernance dit que les règles sont fixées par la direction de Hudson Cab Partners : si elle codécide, il peut y avoir responsabilité conjointe (art. 26), voir section 5. | RGPD art. 4.7, 4.8, 26, 28 ; CEPD, lignes directrices 07/2020 sur les notions de responsable et de sous-traitant |
| Quelle autorité de contrôle est compétente ? | La **CNIL**, autorité du pays de l'établissement qui décide (France). | RGPD art. 55 et 56 |
| Les données sortent-elles de l'UE ? | Dépend de la région du compte Snowflake. **Région du compte : à compléter avec `SELECT CURRENT_REGION();`** → ______. Région UE (ex. `AWS_EU_CENTRAL_1`, `AWS_EU_WEST_1`) : pas de transfert pour l'hébergement. Région hors UE (ex. `AWS_US_EAST_1`) : transfert hors UE, qui doit s'appuyer sur une décision d'adéquation (pour les États-Unis, le cadre EU-US Data Privacy Framework, décision d'exécution (UE) 2023/1795 du 10 juillet 2023, valable seulement pour les entreprises certifiées) ou sur des garanties appropriées (clauses contractuelles types). | RGPD art. 44, 45, 46 |

## 2. Le dispositif de veille

| Source | Type (officielle, professionnelle…) | Ce qu'on y surveille | Fréquence | Outil de suivi |
|---|---|---|---|---|
| CNIL — actualités | officielle (autorité française) | référentiels (gestion du personnel, durées de conservation RH), recommandations, sanctions | lecture hebdomadaire | lecteur RSS (Feedly ou Inoreader), flux `https://www.cnil.fr/fr/rss.xml` |
| CEPD / EDPB — actualités et publications | officielle (autorité européenne) | lignes directrices (pseudonymisation, effacement), rapports des actions coordonnées | lecture hebdomadaire | même lecteur, flux `https://www.edpb.europa.eu/feed/news_en` et `https://www.edpb.europa.eu/feed/publications_en` |
| EUR-Lex | officielle (Journal officiel de l'UE) | modifications du RGPD et actes liés (adéquation, transferts) | mensuelle | alerte EUR-Lex sur le RGPD (compte « Mon EUR-Lex », recherche enregistrée avec alerte e-mail ou flux RSS) |
| NYC TLC (Taxi and Limousine Commission) | officielle (autorité locale des taxis) | règles sur les licences des chauffeurs et les obligations de conservation des employeurs à New York | mensuelle | page des règles de la TLC sur nyc.gov, ajoutée au même lecteur si un flux existe, sinon rappel mensuel |

Les flux CNIL et CEPD ont été vérifiés le 2 décembre 2026 (ils répondent en RSS). Capture de l'abonnement : `docs/capture_veille_abonnement.png` (à faire).

Qui, dans le binôme puis dans l'équipe, lit la veille et décide qu'une nouveauté demande une action : un membre du binôme lit les flux chaque lundi et note les nouveautés ; le binôme décide ensemble s'il faut une fiche. Dans l'équipe, la décision d'agir revient au responsable du traitement, sur avis du DPO.

## 3. Les fiches de veille

### Fiche 1 — Limitation de la conservation

- **Source** : RGPD, art. 5.1.e — [EUR-Lex](https://eur-lex.europa.eu/legal-content/FR/TXT/?uri=CELEX:32016R0679)
- **Date** : 27 avril 2016, applicable depuis le 25 mai 2018 · consultée le 2 décembre 2026
- **Ce que dit le texte** : les données qui identifient une personne ne sont gardées que le temps nécessaire à la finalité. Le RGPD ne fixe aucune durée chiffrée : elle doit être justifiée et documentée.
- **Ce que cela change pour notre entrepôt** : R1 (5 ans après la fin du contrat) doit être appliquée réellement, par une purge automatique (`T_PURGE`) sur `RAW.DRIVERS` et `RAW.DRIVER_SHIFTS`, puis sur `MARTS` à la reconstruction. Les copies (Time Travel, Fail-safe) comptent aussi.
- **Action** : à faire dans ce brief (purge et tâche quotidienne).

### Fiche 2 — Protection dès la conception et sécurité

- **Source** : RGPD, art. 25 et art. 32 — [EUR-Lex](https://eur-lex.europa.eu/legal-content/FR/TXT/?uri=CELEX:32016R0679) ; CEPD, lignes directrices 4/2019 sur l'article 25 (v2, 20 octobre 2020)
- **Date** : 27 avril 2016 · consultée le 2 décembre 2026
- **Ce que dit le texte** : par défaut, seules les données nécessaires à chaque finalité sont accessibles, et pas à un nombre indéterminé de personnes (art. 25.2). La sécurité doit être adaptée au risque, par exemple par pseudonymisation et contrôle des accès (art. 32.1).
- **Ce que cela change pour notre entrepôt** : masquage par défaut des colonnes taguées `DONNEE_PERSONNELLE`, filtre par dépôt, rôles séparés (`GOUVERNANCE` écrit les règles sans lire les données), audit par `ACCESS_HISTORY`.
- **Action** : à faire dans ce brief (jour 2).

### Fiche 3 — Référentiel CNIL des durées de conservation en gestion des ressources humaines

- **Source** : CNIL, référentiel « Les durées de conservation des données à caractère personnel — Gestion des ressources humaines » ([page](https://www.cnil.fr/fr/referentiel-durees-conservation-donnees-rh), [PDF](https://www.cnil.fr/sites/default/files/2026-04/referentiel_durees_de_conservation_gestion_des_ressources_humaines.pdf)), complément du référentiel « gestion du personnel » (délibération n° 2019-160 du 21 novembre 2019)
- **Date** : publié le 2 avril 2026, mis à jour le 20 mai 2026 · consulté le 2 décembre 2026
- **Ce que dit le texte** : il distingue la **base active** (pendant la relation de travail) de l'**archivage intermédiaire**, séparé de la base active et consulté seulement par des personnes habilitées. Le registre unique du personnel se conserve 5 ans à compter du départ du salarié (code du travail, art. R. 1221-26, obligation). Il vise les employeurs dont le personnel relève du droit du travail français.
- **Ce que cela change pour notre entrepôt** : les 5 ans de R1 ressemblent à cette durée française, qui ne s'applique pas directement à des contrats new-yorkais. Surtout, un chauffeur parti reste aujourd'hui dans `DIM_DRIVER` et `MART_DRIVER_MONTHLY`, avec les mêmes accès qu'un chauffeur en poste : ce n'est pas un archivage intermédiaire.
- **Action** : à signaler à la direction (écart, section 4 et README).

### Fiche 4 — Lignes directrices du CEPD sur la pseudonymisation

- **Source** : CEPD, Guidelines 01/2025 on Pseudonymisation — [page](https://www.edpb.europa.eu/our-work-tools/documents/public-consultations/2025/guidelines-012025-pseudonymisation_en)
- **Date** : adoptées en janvier 2025, consultation publique jusqu'au 28 février 2025 ; version définitive à surveiller · consultée le 2 décembre 2026
- **Ce que dit le texte** : des données pseudonymisées (art. 4.5) restent des données personnelles tant qu'on peut les rattacher à une personne avec une information supplémentaire. La pseudonymisation est une mesure de sécurité (art. 25 et 32), pas une sortie du RGPD.
- **Ce que cela change pour notre entrepôt** : `driver_id`, visible de tous, est un pseudonyme ; la table de correspondance est `DIM_DRIVER` en clair, que seuls `RH_PAIE` et `TRANSFORMER` lisent. Les tables vues par `ANALYSTE` restent des données personnelles : masquage, purge et audit s'y appliquent.
- **Action** : aucune nouvelle ; à documenter dans le registre.

### Fiche 5 — Droit à l'effacement et sauvegardes

- **Source** : RGPD, art. 17 ; CEPD, rapport de l'action coordonnée 2025 sur le droit à l'effacement — [communiqué](https://www.edpb.europa.eu/news/edpb-identifies-challenges-hindering-the-full-implementation-of-the-right-to-erasure_en) ; Snowflake, documentation [Fail-safe](https://docs.snowflake.com/en/user-guide/data-failsafe)
- **Date** : communiqué du 18 février 2026 · consulté le 2 décembre 2026
- **Ce que dit le texte** : la personne peut obtenir l'effacement de ses données quand elles ne sont plus nécessaires (art. 17.1.a). Le CEPD relève que les responsables peinent à fixer leurs durées de conservation et à effacer les données dans les sauvegardes.
- **Ce que cela change pour notre entrepôt** : après un `DELETE`, la ligne reste lisible 1 jour par Time Travel (R2), puis 7 jours en Fail-safe, non lisible par nous et non réductible sur une table permanente. L'effacement réel intervient donc environ 8 jours après la purge.
- **Action** : à documenter dans le registre (délai réel) et à signaler à la direction (section 4).

## 4. Le contrat face aux textes

| Règle du contrat | Ce que disent les textes | Source | Conforme ? | Écart et proposition |
|---|---|---|---|---|
| R1 : suppression 5 ans après la fin du contrat | Durée justifiée par la finalité ; aucune durée chiffrée dans le RGPD. 5 ans après le départ = durée du registre unique du personnel en droit français. Après la fin du contrat, les données doivent sortir de la base active. | RGPD art. 5.1.e ; CNIL, référentiel durées RH 2026 ; code du travail art. R. 1221-26 | Partiel | La durée vient du droit français : à justifier par les obligations new-yorkaises (TLC, droit du travail de l'État de New York). Pendant ces 5 ans, un chauffeur parti reste dans la base active avec les mêmes accès. Proposition : ne montrer aux responsables de dépôt et à l'analyste que les chauffeurs en poste, ou isoler les anciens dans une table d'archive réservée à `RH_PAIE`. |
| R2 : Time Travel limité à 1 jour | Effacement des données qui ne sont plus nécessaires ; sécurité adaptée. Fail-safe garde encore 7 jours, non lisible par le client, non réductible sur une table permanente. | RGPD art. 17, art. 32 ; documentation Snowflake Fail-safe | Partiel | R2 est tenable, mais la donnée existe encore 7 jours chez Snowflake : effacement réel environ 8 jours après la purge. À écrire dans le registre. Alternative à proposer : tables transitoires (`TRANSIENT`), sans Fail-safe, pour `RAW`. |
| R3 : fichier RH retiré du stage | Minimisation des copies ; sécurité. | RGPD art. 5.1.c, 5.1.f, 32 | Oui | `PURGE = TRUE` retire le fichier après `COPY INTO`. Le fichier source reste chez les RH et en local (`data/`, exclu de Git) : hors périmètre de l'entrepôt. |
| Matrice des accès (qui voit quoi) | Accès limité au nécessaire pour chaque finalité ; pseudonymisation. | RGPD art. 5.1.c, 25.2, 32 ; CEPD 01/2025 | Oui | Les administrateurs voient les lignes de `RAW` (colonnes masquées) : acceptable, à surveiller par l'audit. Le numéro de licence TLC est public à New York, mais n'est utile qu'à la paie : il reste masqué pour les autres. |
| Règles de qualité (contrat, section 6) | Les données doivent être exactes et tenues à jour. | RGPD art. 5.1.d | Oui | Les règles mesurent et alertent ; elles ne corrigent pas. La correction revient aux RH (source). |
| Fail-safe 7 jours non réductible | Voir R2. | Documentation Snowflake Fail-safe ; RGPD art. 17 | Écart technique | Le contrat ne le mentionne pas. À signaler dans le README et le registre ; pas de contournement sur une table permanente. |

## 5. Ce que la veille ne tranche pas

Questions pour le DPO, puis le conseil juridique de Hudson Cab Partners :

- Hudson Cab Europe est-elle seule responsable du traitement, ou responsable conjointe avec Hudson Cab Partners (art. 26) ?
- Quelle durée de conservation imposent le droit de l'État de New York et la TLC aux employeurs de chauffeurs ? Justifie-t-elle les 5 ans de R1 ?
- Si la région du compte est hors UE : Snowflake est-il certifié au Data Privacy Framework, ou faut-il des clauses contractuelles types ?
- Le délai Fail-safe de 7 jours est-il acceptable au regard de l'art. 17, et doit-il figurer dans l'information des chauffeurs ?
- Base légale exacte (exécution du contrat de travail, obligation légale) : laquelle pour chaque finalité, et une obligation légale américaine peut-elle servir de base (art. 6.3 exige un droit de l'UE ou d'un État membre) ?
