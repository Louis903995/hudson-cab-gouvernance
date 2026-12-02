-- =====================================================================
-- 01_gouvernance.sql — jour 1, étape 10 : ce qui porte les règles, et les droits
-- Le rôle GOUVERNANCE, son schéma, les trois tags, la table QUALITE_RESULTATS,
-- et les droits du rôle des outils (TRANSFORMER) sur ces objets.
-- Exécuter en entier (Cmd+Maj+Entrée). Rejouable.
-- =====================================================================

-- ===================================================================== A. Avec ACCOUNTADMIN
USE SECONDARY ROLES NONE;
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NYC_TAXI_WH;
SET moi = '"' || CURRENT_USER() || '"';   -- entre guillemets : le nom garde sa casse

-- Le rôle qui écrit les règles sans lire les données. Pas rattaché à SYSADMIN.
CREATE ROLE IF NOT EXISTS GOUVERNANCE
  COMMENT = 'Écrit les règles (tags, politiques, correspondance des dépôts). Ne lit pas les données';
GRANT ROLE GOUVERNANCE TO USER IDENTIFIER($moi);

-- Usage du warehouse, de la base, et des schémas RAW et MARTS :
-- il voit les tables (pour y attacher ses politiques), sans pouvoir les lire.
GRANT USAGE ON WAREHOUSE NYC_TAXI_WH TO ROLE GOUVERNANCE;
GRANT USAGE ON DATABASE NYC_TAXI      TO ROLE GOUVERNANCE;
GRANT USAGE ON SCHEMA NYC_TAXI.RAW    TO ROLE GOUVERNANCE;
GRANT USAGE ON SCHEMA NYC_TAXI.MARTS  TO ROLE GOUVERNANCE;

-- Le schéma de gouvernance, dont GOUVERNANCE devient propriétaire
CREATE SCHEMA IF NOT EXISTS NYC_TAXI.GOUVERNANCE
  COMMENT = 'Tags, politiques et tables de la gouvernance';
GRANT OWNERSHIP ON SCHEMA NYC_TAXI.GOUVERNANCE TO ROLE GOUVERNANCE COPY CURRENT GRANTS;

-- Attacher ses politiques à des tables qu'il ne possède pas (jour 2)
GRANT APPLY MASKING POLICY    ON ACCOUNT TO ROLE GOUVERNANCE;
GRANT APPLY ROW ACCESS POLICY ON ACCOUNT TO ROLE GOUVERNANCE;

-- Les tâches planifiées (jour 3) : déjà accordé par 00_installation.sql, répété sans risque
GRANT EXECUTE TASK ON ACCOUNT TO ROLE TRANSFORMER;

-- ===================================================================== B. Avec GOUVERNANCE
USE ROLE GOUVERNANCE;
USE WAREHOUSE NYC_TAXI_WH;

-- Les trois tags du contrat (section 3)
CREATE TAG IF NOT EXISTS NYC_TAXI.GOUVERNANCE.SENSIBILITE
  ALLOWED_VALUES 'public', 'interne', 'confidentiel'
  COMMENT = 'Niveau de sensibilité d''une table cataloguée';

CREATE TAG IF NOT EXISTS NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE
  ALLOWED_VALUES 'nom', 'email', 'telephone', 'date_naissance', 'identifiant_officiel', 'identifiant_interne'
  COMMENT = 'Nature de la donnée personnelle d''une colonne. Déclenche le masquage';

CREATE TAG IF NOT EXISTS NYC_TAXI.GOUVERNANCE.DUREE_CONSERVATION
  COMMENT = 'Durée de conservation d''une table (texte libre)';

-- Les résultats des règles de qualité (contrat, section 1)
CREATE TABLE IF NOT EXISTS NYC_TAXI.GOUVERNANCE.QUALITE_RESULTATS (
    regle         VARCHAR,
    mesure_le     TIMESTAMP_NTZ,
    nb_anomalies  NUMBER,
    seuil         NUMBER(18,2),
    statut        VARCHAR        -- OK ou ALERTE
);

-- ===================================================================== C. Avec GOUVERNANCE, pour le rôle des outils
GRANT USAGE ON SCHEMA NYC_TAXI.GOUVERNANCE TO ROLE TRANSFORMER;
-- Poser les tags sur ses tables (étape 11)
GRANT APPLY ON TAG NYC_TAXI.GOUVERNANCE.SENSIBILITE        TO ROLE TRANSFORMER;
GRANT APPLY ON TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE TO ROLE TRANSFORMER;
GRANT APPLY ON TAG NYC_TAXI.GOUVERNANCE.DUREE_CONSERVATION TO ROLE TRANSFORMER;
-- Enregistrer les mesures de qualité (tâches du jour 3)
GRANT SELECT, INSERT ON TABLE NYC_TAXI.GOUVERNANCE.QUALITE_RESULTATS TO ROLE TRANSFORMER;
-- Créer la vue du catalogue (jour 3)
GRANT CREATE VIEW ON SCHEMA NYC_TAXI.GOUVERNANCE TO ROLE TRANSFORMER;

-- Vérifier : les droits du rôle des outils (lus avec ACCOUNTADMIN, GOUVERNANCE n'y a pas accès),
-- puis 3 tags (dernier résultat affiché)
USE ROLE ACCOUNTADMIN;
SHOW GRANTS TO ROLE TRANSFORMER;
SHOW TAGS IN SCHEMA NYC_TAXI.GOUVERNANCE;
