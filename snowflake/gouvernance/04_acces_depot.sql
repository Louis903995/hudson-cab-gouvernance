-- =====================================================================
-- 04_acces_depot.sql — jour 2, étape 6 : filtrer les lignes par dépôt
-- Avec GOUVERNANCE, après 03_masquage.sql. Exécuter en entier. Rejouable.
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE GOUVERNANCE;
USE WAREHOUSE NYC_TAXI_WH;

-- 1. Qui voit quel dépôt. '*' = tous les dépôts.
--    Ouvrir un dépôt à un rôle = ajouter une ligne, sans toucher à la politique.
CREATE TABLE IF NOT EXISTS NYC_TAXI.GOUVERNANCE.ACCES_DEPOT (
    role_name VARCHAR NOT NULL,
    depot     VARCHAR NOT NULL      -- Bronx, Brooklyn, Queens, ou * pour tous
);
DELETE FROM NYC_TAXI.GOUVERNANCE.ACCES_DEPOT;
INSERT INTO NYC_TAXI.GOUVERNANCE.ACCES_DEPOT (role_name, depot) VALUES
    ('TRANSFORMER',       '*'),       -- sans cette ligne, MARTS se reconstruirait vide, sans erreur
    ('RH_PAIE',           '*'),
    ('ANALYSTE',          '*'),
    ('RESP_DEPOT_QUEENS', 'Queens'),
    ('RESP_DEPOT_BRONX',  'Bronx');
-- Un rôle absent (ACCOUNTADMIN, SYSADMIN, GOUVERNANCE…) ne voit aucune ligne.

-- 2. La politique : TRUE si le rôle actif a droit au dépôt de la ligne.
--    Elle lit ACCES_DEPOT avec les droits de son propriétaire (GOUVERNANCE).
CREATE ROW ACCESS POLICY IF NOT EXISTS NYC_TAXI.GOUVERNANCE.RAP_DEPOT
  AS (depot_ligne VARCHAR) RETURNS BOOLEAN -> FALSE;      -- corps provisoire

ALTER ROW ACCESS POLICY NYC_TAXI.GOUVERNANCE.RAP_DEPOT SET BODY ->
  EXISTS (
    SELECT 1
    FROM NYC_TAXI.GOUVERNANCE.ACCES_DEPOT a
    WHERE a.role_name = CURRENT_ROLE()
      AND a.depot IN (depot_ligne, '*')
  );

-- 3. L'attacher aux deux tables RH de MARTS, sur la colonne depot.
--    DROP ALL ne fait rien s'il n'y a rien ; ADD échouerait si la politique était déjà là.
ALTER TABLE NYC_TAXI.MARTS.DIM_DRIVER DROP ALL ROW ACCESS POLICIES;
ALTER TABLE NYC_TAXI.MARTS.DIM_DRIVER ADD ROW ACCESS POLICY NYC_TAXI.GOUVERNANCE.RAP_DEPOT ON (depot);

ALTER TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY DROP ALL ROW ACCESS POLICIES;
ALTER TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY ADD ROW ACCESS POLICY NYC_TAXI.GOUVERNANCE.RAP_DEPOT ON (depot);

-- Vérifier : la table de correspondance (5 lignes), puis la politique attachée aux 2 tables
SELECT * FROM NYC_TAXI.GOUVERNANCE.ACCES_DEPOT ORDER BY role_name;

SELECT policy_name, policy_kind, ref_entity_name, ref_arg_column_names
FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.POLICY_REFERENCES(POLICY_NAME => 'NYC_TAXI.GOUVERNANCE.RAP_DEPOT'));
