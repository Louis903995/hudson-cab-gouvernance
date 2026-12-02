-- =====================================================================
-- purge_rh.sql — jour 3, étape 1 : règle R1, supprimer les chauffeurs partis depuis plus de 5 ans
-- Avec le rôle des outils. On purge la source (RAW) : MARTS est reconstruit à partir d'elle.
-- R1 s'applique partout : les services du chauffeur (RAW.DRIVER_SHIFTS) sont purgés aussi,
-- AVANT les chauffeurs (sinon on ne saurait plus lesquels supprimer).
-- Exécuter bloc par bloc : compter d'abord, purger ensuite. Rejouable (le 2e passage ne supprime rien).
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;

-- 1. Compter avant de supprimer (au 2 décembre 2026 : 46 chauffeurs, 0 service)
SELECT
    COUNT(*)                                                           AS chauffeurs_a_purger,
    (SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVER_SHIFTS s
      WHERE s.driver_id IN (SELECT driver_id FROM NYC_TAXI.RAW.DRIVERS
                            WHERE end_date < DATEADD(year, -5, CURRENT_DATE())))  AS services_a_purger
FROM NYC_TAXI.RAW.DRIVERS
WHERE end_date < DATEADD(year, -5, CURRENT_DATE());

-- 2. Purger : les services, puis les chauffeurs
DELETE FROM NYC_TAXI.RAW.DRIVER_SHIFTS
WHERE driver_id IN (SELECT driver_id FROM NYC_TAXI.RAW.DRIVERS
                    WHERE end_date < DATEADD(year, -5, CURRENT_DATE()));

DELETE FROM NYC_TAXI.RAW.DRIVERS
WHERE end_date < DATEADD(year, -5, CURRENT_DATE());

-- 3. Propager à MARTS : relancer rh/marts/dim_driver.sql puis rh/marts/mart_driver_monthly.sql
--    (ou laisser la tâche T_TABLES le faire). Les anciennes versions restent lisibles 1 jour
--    par Time Travel (R2, conservation_rh.sql), puis 7 jours en Fail-safe (illisibles).

-- Vérifier : 0 chauffeur à purger ; 354 chauffeurs restent (au 2 décembre 2026)
SELECT
    (SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVERS WHERE end_date < DATEADD(year, -5, CURRENT_DATE())) AS reste_a_purger,
    (SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVERS)                                                    AS chauffeurs,
    (SELECT COUNT(*) FROM NYC_TAXI.RAW.DRIVER_SHIFTS)                                              AS services;
