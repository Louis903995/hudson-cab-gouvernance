-- =====================================================================
-- conservation_rh.sql — jour 3, étape 2 : Time Travel, puis règle R2 (1 jour au plus)
-- Avec le rôle des outils : seul le propriétaire d'une table peut changer sa rétention.
-- Après purge_rh.sql. Exécuter bloc par bloc. Rejouable.
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;

-- ===================================================================== 1. Preuve : une ligne supprimée reste lisible
-- Le dernier DELETE sur RAW.DRIVERS (celui de purge_rh.sql), retrouvé dans l'historique des requêtes
SET qid_purge = (
    SELECT query_id
    FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.QUERY_HISTORY(RESULT_LIMIT => 1000))
    WHERE query_type = 'DELETE'
      AND query_text ILIKE '%DELETE FROM NYC_TAXI.RAW.DRIVERS%'
      AND execution_status = 'SUCCESS'
    ORDER BY start_time DESC
    LIMIT 1);
SELECT $qid_purge;

-- Aujourd'hui vs juste avant la purge : les chauffeurs purgés sont encore lisibles
SELECT
    (SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVERS)                                   AS aujourd_hui,
    (SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVERS BEFORE(STATEMENT => $qid_purge))   AS avant_la_purge;

-- Les lignes elles-mêmes (le rôle des outils les voit en clair)
SELECT driver_id, first_name, last_name, end_date
FROM NYC_TAXI.RAW.DRIVERS BEFORE(STATEMENT => $qid_purge)
WHERE end_date < DATEADD(year, -5, CURRENT_DATE())
ORDER BY driver_id LIMIT 10;

-- Autres formes, à adapter :
--   SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVERS AT(OFFSET => -60*5);                 -- il y a 5 minutes
--   SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVERS BEFORE(STATEMENT => '<query_id>');   -- id copié depuis Query History

-- ===================================================================== 2. Règle R2 : 1 jour de Time Travel au plus
-- Sur chaque table qui contient des données de chauffeurs. Au-delà, 7 jours de Fail-safe
-- (non lisibles, non réductibles sur une table permanente) : à écrire dans le registre.
ALTER TABLE NYC_TAXI.RAW.DRIVERS                SET DATA_RETENTION_TIME_IN_DAYS = 1;
ALTER TABLE NYC_TAXI.RAW.DRIVER_SHIFTS          SET DATA_RETENTION_TIME_IN_DAYS = 1;
ALTER TABLE NYC_TAXI.MARTS.DIM_DRIVER           SET DATA_RETENTION_TIME_IN_DAYS = 1;
ALTER TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY  SET DATA_RETENTION_TIME_IN_DAYS = 1;

-- Vérifier : 4 lignes, retention_time = 1
SELECT table_schema, table_name, retention_time
FROM NYC_TAXI.INFORMATION_SCHEMA.TABLES
WHERE (table_schema = 'RAW'   AND table_name IN ('DRIVERS', 'DRIVER_SHIFTS'))
   OR (table_schema = 'MARTS' AND table_name IN ('DIM_DRIVER', 'MART_DRIVER_MONTHLY'))
ORDER BY table_schema, table_name;
