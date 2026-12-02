-- =====================================================================
-- catalogue_raw_driver_shifts.sql — fiche courte de NYC_TAXI.RAW.DRIVER_SHIFTS
-- Avec le rôle des outils, propriétaire de la table, après 01_gouvernance.sql. Rejouable.
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;

COMMENT ON TABLE NYC_TAXI.RAW.DRIVER_SHIFTS IS
  'Services des chauffeurs transmis par le service RH, copie fidèle de driver_shifts.csv : 1 ligne = 1 prise de poste (date, dépôt, heures, courses, recette). Peut contenir des doublons, retirés dans STAGING. Purgé avec les chauffeurs partis depuis plus de 5 ans (R1). Lu seulement par le rôle des outils. Responsable : équipe data.';

ALTER TABLE NYC_TAXI.RAW.DRIVER_SHIFTS SET TAG
  NYC_TAXI.GOUVERNANCE.SENSIBILITE        = 'confidentiel',
  NYC_TAXI.GOUVERNANCE.DUREE_CONSERVATION = '5 ans après la fin du contrat';

ALTER TABLE NYC_TAXI.RAW.DRIVER_SHIFTS MODIFY COLUMN driver_id SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'identifiant_interne';

-- Vérifier
SELECT level, column_name, tag_name, tag_value
FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('NYC_TAXI.RAW.DRIVER_SHIFTS', 'table'))
ORDER BY level DESC, column_name, tag_name;   -- niveau TABLE (hérité) puis COLUMN
