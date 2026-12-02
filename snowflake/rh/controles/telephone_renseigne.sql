-- Règle de qualité : une requête qui renvoie UNE ligne et UNE colonne,
-- le nombre de lignes en anomalie. Seuil : 5 % des chauffeurs en poste (avertissement).
-- Règle : chaque chauffeur en poste (end_date vide) a un téléphone.
SELECT COUNT(*) AS nb_anomalies
FROM NYC_TAXI.RAW.DRIVERS
WHERE end_date IS NULL
  AND NULLIF(TRIM(phone), '') IS NULL;

-- Le seuil, converti en nombre de chauffeurs au moment de la mesure (utilisé par T_QUALITE) :
--   SELECT ROUND(0.05 * COUNT(*), 2) AS seuil FROM NYC_TAXI.RAW.DRIVERS WHERE end_date IS NULL;
