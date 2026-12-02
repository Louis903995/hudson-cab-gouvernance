-- =====================================================================
-- 05_tests_acces.sql — jour 2, étape 7 : le cahier de tests, exécutable
-- Après 02, 03 et 04. Exécuter UN BLOC À LA FOIS (sélectionner le bloc, Cmd+Entrée),
-- et comparer au résultat attendu écrit en commentaire.
-- Deux chauffeurs témoins : D0001 (Thomas Pierre, Bronx, né le 1957-07-24)
--                           D0003 (Anthony Suarez, Queens, né le 1981-12-07)
-- Volumes attendus AVANT la purge du jour 3 : DIM_DRIVER 400 (Queens 161, Bronx 122, Brooklyn 117),
-- MART_DRIVER_MONTHLY 914 (Queens 365, Bronx 290, Brooklyn 259).
-- Après la purge et la reconstruction de MARTS (au 2 décembre 2026) : DIM_DRIVER 354
-- (Queens 143, Bronx 106, Brooklyn 105) ; MART_DRIVER_MONTHLY inchangée (914).
-- =====================================================================

-- ===================================================================== Test 1 : TRANSFORMER
-- Attendu : 3 dépôts, 400 lignes ; tout en clair (le pipeline doit lire les vraies valeurs).
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;
SELECT depot, COUNT(*) AS nb FROM NYC_TAXI.MARTS.DIM_DRIVER GROUP BY depot ORDER BY depot;
SELECT driver_id, first_name, last_name, email, phone, birth_date, tlc_license_number, depot
FROM NYC_TAXI.MARTS.DIM_DRIVER WHERE driver_id IN ('D0001', 'D0003') ORDER BY driver_id;

-- ===================================================================== Test 2 : RH_PAIE
-- Attendu : 3 dépôts, 400 lignes ; D0001 et D0003 entièrement en clair (vraies adresses e-mail).
USE SECONDARY ROLES NONE;
USE ROLE RH_PAIE;
USE WAREHOUSE NYC_TAXI_WH;
SELECT depot, COUNT(*) AS nb FROM NYC_TAXI.MARTS.DIM_DRIVER GROUP BY depot ORDER BY depot;
SELECT driver_id, first_name, last_name, email, phone, birth_date, tlc_license_number, depot
FROM NYC_TAXI.MARTS.DIM_DRIVER WHERE driver_id IN ('D0001', 'D0003') ORDER BY driver_id;

-- ===================================================================== Test 3 : RESP_DEPOT_QUEENS
-- Attendu : Queens seulement, 161 lignes ; D0003 seul : driver_id, prénom, nom, téléphone en clair,
-- email et licence '***MASQUE***', birth_date NULL. D0001 (Bronx) absent.
USE SECONDARY ROLES NONE;
USE ROLE RESP_DEPOT_QUEENS;
USE WAREHOUSE NYC_TAXI_WH;
SELECT depot, COUNT(*) AS nb FROM NYC_TAXI.MARTS.DIM_DRIVER GROUP BY depot ORDER BY depot;
SELECT driver_id, first_name, last_name, email, phone, birth_date, tlc_license_number, depot
FROM NYC_TAXI.MARTS.DIM_DRIVER WHERE driver_id IN ('D0001', 'D0003') ORDER BY driver_id;
-- Attendu : Queens seulement, 365 lignes ; driver_name en clair
SELECT depot, COUNT(*) AS nb, MAX(driver_name) AS exemple_nom FROM NYC_TAXI.MARTS.MART_DRIVER_MONTHLY GROUP BY depot;

-- ===================================================================== Test 4 : RESP_DEPOT_BRONX
-- Attendu : Bronx seulement, 122 lignes ; D0001 seul : prénom, nom, téléphone en clair,
-- email et licence '***MASQUE***', birth_date NULL.
USE SECONDARY ROLES NONE;
USE ROLE RESP_DEPOT_BRONX;
USE WAREHOUSE NYC_TAXI_WH;
SELECT depot, COUNT(*) AS nb FROM NYC_TAXI.MARTS.DIM_DRIVER GROUP BY depot ORDER BY depot;
SELECT driver_id, first_name, last_name, email, phone, birth_date, tlc_license_number, depot
FROM NYC_TAXI.MARTS.DIM_DRIVER WHERE driver_id IN ('D0001', 'D0003') ORDER BY driver_id;

-- ===================================================================== Test 5 : ANALYSTE
-- Attendu : 3 dépôts, 400 lignes ; driver_id en clair, prénom, nom, email, téléphone, licence
-- '***MASQUE***', birth_date 1957-01-01 (D0001) et 1981-01-01 (D0003).
USE SECONDARY ROLES NONE;
USE ROLE ANALYSTE;
USE WAREHOUSE NYC_TAXI_WH;
SELECT depot, COUNT(*) AS nb FROM NYC_TAXI.MARTS.DIM_DRIVER GROUP BY depot ORDER BY depot;
SELECT driver_id, first_name, last_name, email, phone, birth_date, tlc_license_number, depot
FROM NYC_TAXI.MARTS.DIM_DRIVER WHERE driver_id IN ('D0001', 'D0003') ORDER BY driver_id;
-- Attendu : driver_name '***MASQUE***' partout, 914 lignes
SELECT COUNT(*) AS nb, MAX(driver_name) AS exemple_nom FROM NYC_TAXI.MARTS.MART_DRIVER_MONTHLY;
-- Attendu : 3 lignes, DIM_DEPOT lisible sans filtre
SELECT * FROM NYC_TAXI.MARTS.DIM_DEPOT;

-- ===================================================================== Test 6 : GOUVERNANCE
-- Attendu : ERREUR « Object 'NYC_TAXI.MARTS.DIM_DRIVER' does not exist or not authorized ».
-- Il voit la table (USAGE sur MARTS) pour y attacher ses politiques, mais n'a pas le droit de la lire.
USE SECONDARY ROLES NONE;
USE ROLE GOUVERNANCE;
USE WAREHOUSE NYC_TAXI_WH;
SELECT COUNT(*) AS nb FROM NYC_TAXI.MARTS.DIM_DRIVER;

-- ===================================================================== Test 7 : ACCOUNTADMIN
-- Attendu : la requête passe (ACCOUNTADMIN hérite de SELECT via SYSADMIN → TRANSFORMER),
-- mais 0 ligne : ACCOUNTADMIN n'est pas dans ACCES_DEPOT, et la politique regarde CURRENT_ROLE(),
-- pas la puissance du rôle. Sur RAW (non filtré), il voit les lignes, colonnes personnelles masquées.
USE SECONDARY ROLES NONE;
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NYC_TAXI_WH;
SELECT COUNT(*) AS nb FROM NYC_TAXI.MARTS.DIM_DRIVER;                                  -- 0
SELECT driver_id, first_name, email, birth_date FROM NYC_TAXI.RAW.DRIVERS
WHERE driver_id IN ('D0001', 'D0003') ORDER BY driver_id;                              -- D0001, D0003 / ***MASQUE*** / NULL

-- ===================================================================== Test 8 : rôles secondaires (le piège)
-- Sans USE SECONDARY ROLES NONE, les droits de lecture s'additionnent (GOUVERNANCE lit grâce
-- aux autres rôles), mais les politiques ne regardent que le rôle principal : 0 ligne.
USE SECONDARY ROLES ALL;
USE ROLE GOUVERNANCE;
USE WAREHOUSE NYC_TAXI_WH;
SELECT COUNT(*) AS nb FROM NYC_TAXI.MARTS.DIM_DRIVER;                                  -- 0, sans erreur
USE SECONDARY ROLES NONE;
