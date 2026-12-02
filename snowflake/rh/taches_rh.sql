-- =====================================================================
-- taches_rh.sql — jour 3, étape 6 : chaque nuit, purger, contrôler, puis reconstruire MARTS
-- Avec le rôle des outils (propriétaire des tâches ; EXECUTE TASK reçu à l'installation).
-- T_PURGE (racine, 3 h, heure de Paris) → T_QUALITE → T_TABLES.
-- T_QUALITE lève une erreur si la règle bloquante service_rattache dépasse son seuil :
-- T_TABLES ne part pas, MARTS n'est pas reconstruit.
-- Exécuter bloc par bloc. Rejouable (la racine est suspendue avant de recréer le graphe).
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;

-- ===================================================================== 1. Suspendre la racine (si elle existe)
-- On ne modifie pas une tâche d'un graphe dont la racine tourne.
ALTER TASK IF EXISTS NYC_TAXI.MARTS.T_PURGE SUSPEND;

-- ===================================================================== 2. Les tâches
-- La racine : règle R1 (même requêtes que purge_rh.sql), les services puis les chauffeurs.
CREATE OR REPLACE TASK NYC_TAXI.MARTS.T_PURGE
  WAREHOUSE = NYC_TAXI_WH
  SCHEDULE = 'USING CRON 0 3 * * * Europe/Paris'
  COMMENT = 'R1 : supprime de RAW les chauffeurs partis depuis plus de 5 ans, et leurs services'
AS
EXECUTE IMMEDIATE $$
BEGIN
  DELETE FROM NYC_TAXI.RAW.DRIVER_SHIFTS
  WHERE driver_id IN (SELECT driver_id FROM NYC_TAXI.RAW.DRIVERS
                      WHERE end_date < DATEADD(year, -5, CURRENT_DATE()));
  DELETE FROM NYC_TAXI.RAW.DRIVERS
  WHERE end_date < DATEADD(year, -5, CURRENT_DATE());
  RETURN 'Purge faite';
END;
$$;

-- Le contrôle : mesure les 4 règles (fichiers de rh/controles/), enregistre, puis bloque si besoin.
-- On ENREGISTRE d'abord, on lève l'erreur ensuite : la mesure reste, même quand la chaîne s'arrête.
CREATE OR REPLACE TASK NYC_TAXI.MARTS.T_QUALITE
  WAREHOUSE = NYC_TAXI_WH
  COMMENT = 'Mesure les règles de qualité sur RAW, les enregistre, échoue si service_rattache dépasse 50'
  AFTER NYC_TAXI.MARTS.T_PURGE
AS
EXECUTE IMMEDIATE $$
DECLARE
  nb_licence      INTEGER;
  nb_service      INTEGER;
  nb_email        INTEGER;
  nb_tel          INTEGER;
  seuil_tel       NUMBER(18,2);
  seuil_service   INTEGER DEFAULT 50;      -- seuil de la règle bloquante (contrat, section 6)
  bloquee EXCEPTION (-20001, 'Règle bloquante service_rattache en dépassement : MARTS non reconstruit');
BEGIN
  -- licence_unique
  SELECT COUNT(*) - COUNT(DISTINCT tlc_license_number) INTO :nb_licence FROM NYC_TAXI.RAW.DRIVERS;
  -- service_rattache
  SELECT COUNT(*) INTO :nb_service
  FROM NYC_TAXI.RAW.DRIVER_SHIFTS s
  WHERE NOT EXISTS (SELECT 1 FROM NYC_TAXI.RAW.DRIVERS d WHERE d.driver_id = s.driver_id);
  -- email_valide
  SELECT COUNT(*) INTO :nb_email FROM NYC_TAXI.RAW.DRIVERS
  WHERE email IS NULL OR NOT CONTAINS(email, '@');
  -- telephone_renseigne, et son seuil : 5 % des chauffeurs en poste, en nombre
  SELECT COUNT_IF(NULLIF(TRIM(phone), '') IS NULL), ROUND(0.05 * COUNT(*), 2)
    INTO :nb_tel, :seuil_tel
  FROM NYC_TAXI.RAW.DRIVERS WHERE end_date IS NULL;

  INSERT INTO NYC_TAXI.GOUVERNANCE.QUALITE_RESULTATS (regle, mesure_le, nb_anomalies, seuil, statut)
            SELECT 'licence_unique',      CURRENT_TIMESTAMP()::timestamp_ntz, :nb_licence, 0,              IFF(:nb_licence <= 0, 'OK', 'ALERTE')
  UNION ALL SELECT 'service_rattache',    CURRENT_TIMESTAMP()::timestamp_ntz, :nb_service, :seuil_service, IFF(:nb_service <= :seuil_service, 'OK', 'ALERTE')
  UNION ALL SELECT 'email_valide',        CURRENT_TIMESTAMP()::timestamp_ntz, :nb_email,   0,              IFF(:nb_email <= 0, 'OK', 'ALERTE')
  UNION ALL SELECT 'telephone_renseigne', CURRENT_TIMESTAMP()::timestamp_ntz, :nb_tel,     :seuil_tel,     IFF(:nb_tel <= :seuil_tel, 'OK', 'ALERTE');

  IF (nb_service > seuil_service) THEN
    RAISE bloquee;
  END IF;
  RETURN 'Qualité passée';
END;
$$;

-- La reconstruction : les 3 INSERT OVERWRITE de rh/marts/, sans leurs lignes USE.
CREATE OR REPLACE TASK NYC_TAXI.MARTS.T_TABLES
  WAREHOUSE = NYC_TAXI_WH
  COMMENT = 'Reconstruit DIM_DEPOT, DIM_DRIVER et MART_DRIVER_MONTHLY, seulement si T_QUALITE a réussi'
  AFTER NYC_TAXI.MARTS.T_QUALITE
AS
EXECUTE IMMEDIATE $$
BEGIN
  INSERT OVERWRITE INTO NYC_TAXI.MARTS.DIM_DEPOT (depot, quartier, ouvert_en, nb_places) VALUES
      ('Bronx',    'Hunts Point',       2009, 140),
      ('Brooklyn', 'East New York',     2011, 120),
      ('Queens',   'Long Island City',  2008, 180);

  INSERT OVERWRITE INTO NYC_TAXI.MARTS.DIM_DRIVER
  SELECT
      driver_id, first_name, last_name, email, phone, birth_date, tlc_license_number, depot,
      hire_date, end_date,
      end_date IS NULL                                                                AS is_active,
      ROUND(DATEDIFF(day, hire_date, COALESCE(end_date, CURRENT_DATE())) / 365.25, 1) AS tenure_years
  FROM NYC_TAXI.STAGING.STG_RH__DRIVERS;

  INSERT OVERWRITE INTO NYC_TAXI.MARTS.MART_DRIVER_MONTHLY
  SELECT
      DATE_TRUNC('month', s.shift_date)::date     AS activity_month,
      s.driver_id,
      d.first_name || ' ' || d.last_name          AS driver_name,
      s.depot,
      COUNT(*)                                    AS nb_shifts,
      ROUND(SUM(s.hours_worked), 1)               AS hours_worked,
      SUM(s.trips_count)                          AS trips_count,
      ROUND(SUM(s.revenue_usd), 2)                AS revenue_usd
  FROM NYC_TAXI.STAGING.STG_RH__DRIVER_SHIFTS s
  LEFT JOIN NYC_TAXI.MARTS.DIM_DRIVER d ON d.driver_id = s.driver_id
  GROUP BY 1, 2, 3, 4;

  RETURN 'MARTS reconstruit';
END;
$$;

-- ===================================================================== 3. Activer, lancer, regarder
-- Activer la racine ET les tâches qui en dépendent
SELECT SYSTEM$TASK_DEPENDENTS_ENABLE('NYC_TAXI.MARTS.T_PURGE');

-- Lancer tout de suite, sans attendre 3 h
EXECUTE TASK NYC_TAXI.MARTS.T_PURGE;

-- Attendre une à deux minutes, puis relancer ces deux requêtes.
-- Attendu : T_PURGE, T_QUALITE, T_TABLES en SUCCEEDED ; 4 lignes de plus dans QUALITE_RESULTATS
-- (sur les données du kit : licence_unique 4 ALERTE, service_rattache 25 OK, email_valide 7 ALERTE,
--  telephone_renseigne 12 OK, seuil 14.50).
-- Snowsight : Databases → NYC_TAXI → MARTS → Tasks → T_PURGE → onglets Graph et Run History.
SELECT name, state, error_message, scheduled_time, completed_time
FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.TASK_HISTORY())
WHERE name IN ('T_PURGE', 'T_QUALITE', 'T_TABLES') AND state <> 'SCHEDULED'
ORDER BY scheduled_time DESC, completed_time DESC
LIMIT 15;

SELECT * FROM NYC_TAXI.GOUVERNANCE.QUALITE_RESULTATS ORDER BY mesure_le DESC, regle;

-- ===================================================================== 4. Prouver que la règle bloque (à faire à la main)
-- 1) ALTER TASK NYC_TAXI.MARTS.T_PURGE SUSPEND;
-- 2) Dans le bloc T_QUALITE ci-dessus, remplacer  seuil_service INTEGER DEFAULT 50  par  DEFAULT 10
--    (25 services orphelins dans les données du kit), puis ré-exécuter le CREATE OR REPLACE TASK T_QUALITE.
-- 3) SELECT SYSTEM$TASK_DEPENDENTS_ENABLE('NYC_TAXI.MARTS.T_PURGE');
--    EXECUTE TASK NYC_TAXI.MARTS.T_PURGE;
-- 4) Attendre, relancer les deux requêtes du bloc 3. Attendu : T_QUALITE FAILED avec le message
--    « Règle bloquante service_rattache… », une ligne service_rattache ALERTE (seuil 10),
--    T_TABLES non exécutée (absente de l'historique, ou sans SUCCEEDED pour ce lancement).
-- 5) Remettre DEFAULT 50 : refaire les étapes 1 à 3 (suspendre, recréer T_QUALITE, réactiver).

-- ===================================================================== 5. À la fin du brief : arrêter
-- Une tâche activée tourne chaque nuit et consomme des crédits.
--   ALTER TASK NYC_TAXI.MARTS.T_PURGE SUSPEND;
