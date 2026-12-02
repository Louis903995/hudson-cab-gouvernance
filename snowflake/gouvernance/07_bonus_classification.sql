-- =====================================================================
-- 07_bonus_classification.sql — bonus 1 : la classification automatique de Snowflake sur RAW.DRIVERS
-- Avec le rôle des outils (propriétaire de la table : il lit les valeurs en clair).
-- Ne pose aucun tag : on compare seulement ses propositions à l'inventaire du jour 1 (REGISTRE.md).
-- Exécuter en entier.
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;

-- 1. Classer : renvoie un JSON avec, par colonne, une catégorie sémantique (NAME, EMAIL, PHONE_NUMBER,
--    DATE_OF_BIRTH…) et une catégorie de confidentialité (IDENTIFIER, QUASI_IDENTIFIER, SENSITIVE).
SELECT SYSTEM$CLASSIFY('NYC_TAXI.RAW.DRIVERS', {'auto_tag': false}) AS resultat;

-- 2. Le lire en tableau : une ligne par colonne reconnue (s'appuie sur la requête précédente)
SELECT
    c.key                                                         AS colonne,
    c.value:"recommendation":"semantic_category"::string          AS categorie_semantique,
    c.value:"recommendation":"privacy_category"::string           AS categorie_confidentialite,
    c.value:"recommendation":"confidence"::string                 AS confiance
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID())) r,
     LATERAL FLATTEN(input => PARSE_JSON(TO_VARCHAR(r.resultat)):"classification_result") c
ORDER BY colonne;
