-- =====================================================================
-- 03_masquage.sql — jour 2, étape 5 : masquer les colonnes taguées DONNEE_PERSONNELLE
-- Avec GOUVERNANCE, après 01_gouvernance.sql et les fiches de catalogue (les tags sont posés).
-- Exécuter en entier. Rejouable : CREATE ... IF NOT EXISTS, puis ALTER ... SET BODY.
--
-- Règles (contrat, section 4) :
--   driver_id (identifiant_interne)      → en clair pour tous
--   TRANSFORMER, RH_PAIE                 → tout en clair
--   RESP_DEPOT_QUEENS / RESP_DEPOT_BRONX → nom et téléphone en clair, le reste masqué
--   ANALYSTE                             → année de naissance seulement, le reste masqué
--   tous les autres (ACCOUNTADMIN, SYSADMIN, GOUVERNANCE…) → masqué
-- Texte masqué : '***MASQUE***'. Date masquée : NULL (une politique renvoie le type qu'elle reçoit).
-- =====================================================================
USE SECONDARY ROLES NONE;
USE ROLE GOUVERNANCE;
USE WAREHOUSE NYC_TAXI_WH;

-- 1. Politique pour le texte : corps provisoire, puis le vrai corps
CREATE MASKING POLICY IF NOT EXISTS NYC_TAXI.GOUVERNANCE.PM_DONNEE_PERSO_TEXTE
  AS (val STRING) RETURNS STRING -> '***MASQUE***';

ALTER MASKING POLICY NYC_TAXI.GOUVERNANCE.PM_DONNEE_PERSO_TEXTE SET BODY ->
  CASE
    -- l'identifiant interne reste visible de tous : compter et joindre sans nommer
    WHEN SYSTEM$GET_TAG_ON_CURRENT_COLUMN('NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE') = 'identifiant_interne'
      THEN val
    -- le pipeline doit lire les vraies valeurs (sinon il recopie le masque dans MARTS) ; la paie voit tout
    WHEN CURRENT_ROLE() IN ('TRANSFORMER', 'RH_PAIE')
      THEN val
    -- les responsables de dépôt appellent leurs chauffeurs
    WHEN CURRENT_ROLE() IN ('RESP_DEPOT_QUEENS', 'RESP_DEPOT_BRONX')
         AND SYSTEM$GET_TAG_ON_CURRENT_COLUMN('NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE') IN ('nom', 'telephone')
      THEN val
    ELSE '***MASQUE***'
  END;

-- 2. Politique pour les dates (birth_date)
CREATE MASKING POLICY IF NOT EXISTS NYC_TAXI.GOUVERNANCE.PM_DONNEE_PERSO_DATE
  AS (val DATE) RETURNS DATE -> NULL;

ALTER MASKING POLICY NYC_TAXI.GOUVERNANCE.PM_DONNEE_PERSO_DATE SET BODY ->
  CASE
    WHEN CURRENT_ROLE() IN ('TRANSFORMER', 'RH_PAIE')
      THEN val
    -- l'analyste ne garde que l'année : la date est ramenée au 1er janvier
    WHEN CURRENT_ROLE() = 'ANALYSTE'
         AND SYSTEM$GET_TAG_ON_CURRENT_COLUMN('NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE') = 'date_naissance'
      THEN DATE_FROM_PARTS(YEAR(val), 1, 1)
    ELSE NULL
  END;

-- 3. Attacher les deux politiques AU TAG : toute colonne taguée est protégée, aujourd'hui et demain.
--    Échoue si c'est déjà fait : le bloc attrape l'erreur pour que le script reste rejouable.
EXECUTE IMMEDIATE $$
BEGIN
  ALTER TAG NYC_TAXI.GOUVERNANCE.DONNEE_PERSONNELLE SET
    MASKING POLICY NYC_TAXI.GOUVERNANCE.PM_DONNEE_PERSO_TEXTE,
    MASKING POLICY NYC_TAXI.GOUVERNANCE.PM_DONNEE_PERSO_DATE;
  RETURN 'Politiques attachées au tag.';
EXCEPTION
  WHEN STATEMENT_ERROR THEN
    RETURN 'Non attachées, lire le message (déjà attachées ?) : ' || SQLERRM;
END;
$$;

-- Vérifier : sur DIM_DRIVER, une ligne par colonne taguée et par politique (via le tag)
SELECT policy_name, policy_kind, ref_entity_name, ref_column_name, tag_name, policy_status
FROM TABLE(NYC_TAXI.INFORMATION_SCHEMA.POLICY_REFERENCES(
  REF_ENTITY_NAME => 'NYC_TAXI.MARTS.DIM_DRIVER', REF_ENTITY_DOMAIN => 'TABLE'))
ORDER BY ref_column_name;
