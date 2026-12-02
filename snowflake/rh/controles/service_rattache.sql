-- Règle de qualité BLOQUANTE : une requête qui renvoie UNE ligne et UNE colonne,
-- le nombre de lignes en anomalie. Seuil : 50 services (au-delà, T_TABLES ne reconstruit pas MARTS).
-- Règle : chaque service appartient à un chauffeur connu de RAW.DRIVERS.
SELECT COUNT(*) AS nb_anomalies
FROM NYC_TAXI.RAW.DRIVER_SHIFTS s
WHERE NOT EXISTS (SELECT 1 FROM NYC_TAXI.RAW.DRIVERS d WHERE d.driver_id = s.driver_id);
