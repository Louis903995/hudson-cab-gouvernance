-- =====================================================================
-- catalogue_mart_driver_monthly.sql — fiche courte de NYC_TAXI.MARTS.MART_DRIVER_MONTHLY
-- Avec le rôle des outils, propriétaire de la table, après 01_gouvernance.sql. Rejouable.
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE TRANSFORMER;
USE WAREHOUSE NYC_TAXI_WH;

COMMENT ON TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY IS
  'Activité mensuelle des chauffeurs : 1 ligne = 1 chauffeur, 1 mois, 1 dépôt (services, heures, courses, recette en dollars). Reconstruite chaque jour (tâche T_TABLES) depuis les services et DIM_DRIVER. Lignes filtrées par dépôt. Responsable : équipe data.';

ALTER TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY SET TAG
  NYC_TAXI.GOUVERNANCE.SENSIBILITE        = 'confidentiel',
  NYC_TAXI.GOUVERNANCE.DUREE_CONSERVATION = '5 ans après la fin du contrat';

-- driver_name est calculé à partir du prénom et du nom : c'est une donnée personnelle
ALTER TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY MODIFY COLUMN driver_id   SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'identifiant_interne';
ALTER TABLE NYC_TAXI.MARTS.MART_DRIVER_MONTHLY MODIFY COLUMN driver_name SET TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE = 'nom';

-- Vérifier
SELECT level, column_name, tag_name, tag_value
FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('NYC_TAXI.MARTS.MART_DRIVER_MONTHLY', 'table'))
ORDER BY level DESC, column_name, tag_name;   -- niveau TABLE (hérité) puis COLUMN
