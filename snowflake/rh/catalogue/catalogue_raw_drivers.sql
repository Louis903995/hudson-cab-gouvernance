-- =====================================================================
-- catalogue_raw_drivers.sql — fiche complète de NYC_TAXI.RAW.DRIVERS
-- Avec le rôle des outils, propriétaire de la table, après 01_gouvernance.sql. Rejouable.
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;

-- 1. La table
COMMENT ON TABLE NYC_TAXI.RAW.DRIVERS IS
  'Fichier du personnel chauffeurs transmis par le service RH, copie fidèle de drivers.csv : 1 ligne = 1 chauffeur, en poste ou parti. Chargé par COPY INTO depuis le stage RH_STAGE. Purgé chaque jour des chauffeurs partis depuis plus de 5 ans (R1). Lu seulement par le rôle des outils. Responsable : équipe data.';

-- 2. Les colonnes
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.driver_id          IS 'Identifiant attribué par Hudson Cab (D0001…). Ne nomme personne : sert à compter et à joindre les services.';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.first_name         IS 'Prénom du chauffeur, tel que saisi par les RH.';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.last_name          IS 'Nom de famille du chauffeur, tel que saisi par les RH.';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.email              IS 'Adresse e-mail personnelle de contact. Non nettoyée : quelques valeurs sans @ (règle email_valide).';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.phone              IS 'Téléphone personnel, format libre (+1 (917) 555-0000). Peut être vide (règle telephone_renseigne).';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.birth_date         IS 'Date de naissance complète. L''analyste n''en voit que l''année.';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.tlc_license_number IS 'Numéro de licence délivré par la Taxi and Limousine Commission : identifie le chauffeur hors de l''entreprise. Doit être unique (règle licence_unique).';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.depot              IS 'Dépôt de rattachement, brut : casse et espaces non corrigés (queens, BRONX ). Nettoyé dans STAGING.';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.hire_date          IS 'Date d''embauche chez Hudson Cab.';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS.end_date           IS 'Date de fin de contrat ; vide = chauffeur en poste. Point de départ du délai de 5 ans de la purge (R1).';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS._source_file       IS 'Colonne technique : nom du fichier chargé sur le stage.';
COMMENT ON COLUMN NYC_TAXI.RAW.DRIVERS._loaded_at         IS 'Colonne technique : date et heure du chargement (COPY INTO).';

-- 3. Les tags : sur la table, puis sur chaque colonne personnelle
ALTER TABLE NYC_TAXI.RAW.DRIVERS SET TAG
  NYC_TAXI.GOUVERNANCE.SENSIBILITE        = 'confidentiel',
  NYC_TAXI.GOUVERNANCE.DUREE_CONSERVATION = '5 ans après la fin du contrat';

ALTER TABLE NYC_TAXI.RAW.DRIVERS MODIFY COLUMN driver_id          SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'identifiant_interne';
ALTER TABLE NYC_TAXI.RAW.DRIVERS MODIFY COLUMN first_name         SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'nom';
ALTER TABLE NYC_TAXI.RAW.DRIVERS MODIFY COLUMN last_name          SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'nom';
ALTER TABLE NYC_TAXI.RAW.DRIVERS MODIFY COLUMN email              SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'email';
ALTER TABLE NYC_TAXI.RAW.DRIVERS MODIFY COLUMN phone              SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'telephone';
ALTER TABLE NYC_TAXI.RAW.DRIVERS MODIFY COLUMN birth_date         SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'date_naissance';
ALTER TABLE NYC_TAXI.RAW.DRIVERS MODIFY COLUMN tlc_license_number SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'identifiant_officiel';

-- 4. Vérifier : 12 colonnes décrites, puis les tags (2 au niveau table, 7 colonnes personnelles)
SELECT column_name, comment FROM NYC_TAXI.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema = 'RAW' AND table_name = 'DRIVERS' ORDER BY ordinal_position;

SELECT level, column_name, tag_name, tag_value
FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('NYC_TAXI.RAW.DRIVERS', 'table'))
ORDER BY level DESC, column_name, tag_name;   -- niveau TABLE (hérité) puis COLUMN
