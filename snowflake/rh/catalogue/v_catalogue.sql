-- =====================================================================
-- v_catalogue.sql — jour 3, étape 5 : la vue du catalogue GOUVERNANCE.V_CATALOGUE
-- Avec le rôle des outils (GOUVERNANCE ne voit pas les tables ; TRANSFORMER a reçu CREATE VIEW
-- sur le schéma au jour 1). Après les fiches de catalogue. Exécuter en entier. Rejouable.
-- Une ligne par colonne des 3 tables de MARTS : table, colonne, type, descriptions, tags.
-- INFORMATION_SCHEMA dépend du rôle qui lit la vue : c'est pourquoi elle ne porte que sur MARTS.
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;

CREATE OR REPLACE VIEW NYC_TAXI.GOUVERNANCE.V_CATALOGUE
  COMMENT = 'Catalogue des tables de MARTS : une ligne par colonne, avec sa description et ses tags'
AS
WITH tags AS (
    -- un appel par table ; les tags de la table (SENSIBILITE, DUREE_CONSERVATION) sont hérités par chaque colonne
    SELECT object_schema, object_name, column_name, tag_name, tag_value
    FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('NYC_TAXI.MARTS.DIM_DRIVER', 'table'))
    UNION ALL
    SELECT object_schema, object_name, column_name, tag_name, tag_value
    FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('NYC_TAXI.MARTS.MART_DRIVER_MONTHLY', 'table'))
    UNION ALL
    SELECT object_schema, object_name, column_name, tag_name, tag_value
    FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('NYC_TAXI.MARTS.DIM_DEPOT', 'table'))
)
SELECT
    c.table_name,
    t.comment                                                        AS description_table,
    c.column_name,
    c.ordinal_position,
    c.data_type,
    c.comment                                                        AS description,
    MAX(IFF(g.tag_name = 'SENSIBILITE',        g.tag_value, NULL))   AS sensibilite,
    MAX(IFF(g.tag_name = 'DONNEE_PERSONNELLE', g.tag_value, NULL))   AS donnee_personnelle,
    MAX(IFF(g.tag_name = 'DUREE_CONSERVATION', g.tag_value, NULL))   AS duree_conservation
FROM NYC_TAXI.INFORMATION_SCHEMA.COLUMNS c
JOIN NYC_TAXI.INFORMATION_SCHEMA.TABLES t
  ON t.table_schema = c.table_schema AND t.table_name = c.table_name
LEFT JOIN tags g
  ON g.object_schema = c.table_schema AND g.object_name = c.table_name AND g.column_name = c.column_name
WHERE c.table_schema = 'MARTS'
  AND c.table_name IN ('DIM_DRIVER', 'MART_DRIVER_MONTHLY', 'DIM_DEPOT')
GROUP BY 1, 2, 3, 4, 5, 6;

-- La lecture pour les rôles métier (les droits sur les vues futures, posés en 02, font déjà de même)
GRANT SELECT ON VIEW NYC_TAXI.GOUVERNANCE.V_CATALOGUE TO ROLE ANALYSTE;
GRANT SELECT ON VIEW NYC_TAXI.GOUVERNANCE.V_CATALOGUE TO ROLE RH_PAIE;
GRANT SELECT ON VIEW NYC_TAXI.GOUVERNANCE.V_CATALOGUE TO ROLE RESP_DEPOT_QUEENS;
GRANT SELECT ON VIEW NYC_TAXI.GOUVERNANCE.V_CATALOGUE TO ROLE RESP_DEPOT_BRONX;

-- Vérifier avec le propriétaire : 24 lignes (12 + 8 + 4)
SELECT * FROM NYC_TAXI.GOUVERNANCE.V_CATALOGUE ORDER BY table_name, ordinal_position;

-- Test : la même vue lue par l'analyste. Attendu : les 3 tables, 24 lignes, avec leurs tags.
USE ROLE ANALYSTE;
USE WAREHOUSE NYC_TAXI_WH;
SELECT table_name, COUNT(*) AS nb_colonnes, COUNT(donnee_personnelle) AS nb_colonnes_personnelles
FROM NYC_TAXI.GOUVERNANCE.V_CATALOGUE GROUP BY table_name ORDER BY table_name;
