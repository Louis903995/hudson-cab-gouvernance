-- Règle de qualité : une requête qui renvoie UNE ligne et UNE colonne,
-- le nombre de lignes en anomalie. Seuil : 0 (avertissement).
-- Règle : l'e-mail contient un @ (un e-mail vide est aussi une anomalie).
SELECT COUNT(*) AS nb_anomalies
FROM NYC_TAXI.RAW.DRIVERS
WHERE email IS NULL OR NOT CONTAINS(email, '@');
