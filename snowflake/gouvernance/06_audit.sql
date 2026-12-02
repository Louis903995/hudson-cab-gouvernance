-- =====================================================================
-- 06_audit.sql — jour 3, étape 8 : qui a lu DIM_DRIVER ces 7 derniers jours, et avec quel rôle
-- Avec ACCOUNTADMIN (seul à lire SNOWFLAKE.ACCOUNT_USAGE ici). Exécuter en entier.
-- ACCESS_HISTORY dit quels objets et colonnes ont été lus ; le rôle vient de QUERY_HISTORY (jointure sur query_id).
-- Les deux vues ont jusqu'à 3 h de retard : les lectures de la dernière heure peuvent manquer.
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NYC_TAXI_WH;

-- 1. Le détail : une ligne par requête qui a lu DIM_DRIVER
WITH lectures AS (
    -- base_objects_accessed est une liste JSON : LATERAL FLATTEN la déplie, une ligne par objet lu
    SELECT
        ah.query_id,
        ah.query_start_time,
        ah.user_name,
        obj.value:"objectName"::string   AS objet,
        obj.value:"columns"              AS colonnes_lues
    FROM SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY ah,
         LATERAL FLATTEN(input => ah.base_objects_accessed) obj
    WHERE ah.query_start_time >= DATEADD(day, -7, CURRENT_TIMESTAMP())
      AND obj.value:"objectName"::string = 'NYC_TAXI.MARTS.DIM_DRIVER'
)
SELECT
    l.query_start_time,
    l.user_name,
    qh.role_name,
    l.objet,
    ARRAY_SIZE(l.colonnes_lues)          AS nb_colonnes_lues,
    l.colonnes_lues,
    LEFT(qh.query_text, 120)             AS debut_requete
FROM lectures l
JOIN SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY qh
  ON qh.query_id = l.query_id
WHERE qh.start_time >= DATEADD(day, -7, CURRENT_TIMESTAMP())
ORDER BY l.query_start_time DESC;

-- 2. La synthèse : combien de lectures par utilisateur et par rôle
WITH lectures AS (
    SELECT ah.query_id, ah.user_name
    FROM SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY ah,
         LATERAL FLATTEN(input => ah.base_objects_accessed) obj
    WHERE ah.query_start_time >= DATEADD(day, -7, CURRENT_TIMESTAMP())
      AND obj.value:"objectName"::string = 'NYC_TAXI.MARTS.DIM_DRIVER'
)
SELECT l.user_name, qh.role_name, COUNT(DISTINCT l.query_id) AS nb_lectures,
       MIN(qh.start_time) AS premiere, MAX(qh.start_time) AS derniere
FROM lectures l
JOIN SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY qh ON qh.query_id = l.query_id
WHERE qh.start_time >= DATEADD(day, -7, CURRENT_TIMESTAMP())
GROUP BY 1, 2
ORDER BY nb_lectures DESC;
