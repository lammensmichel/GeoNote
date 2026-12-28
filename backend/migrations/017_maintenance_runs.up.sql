-- =============================================================
-- Migration 017 : suivi des taches de maintenance (ticket #4).
-- Additive : une nouvelle table, aucune donnee existante touchee.
--
-- Une ligne par tache (aujourd'hui seulement 'purge_expired', l'effacement
-- des messages expires depuis plus de 30 jours). Elle sert a deux choses :
--  - l'API de production ne lance la tache qu'une fois par 24 h, quel que
--    soit le nombre d'instances (internal/service/retention.go) ;
--  - la trace du dernier passage : sa date et le nombre de messages
--    effaces. Aucune donnee personnelle (pas de lien vers users).
-- =============================================================

CREATE TABLE IF NOT EXISTS maintenance_runs (
    name           TEXT PRIMARY KEY,
    -- Debut du dernier passage reserve (une instance l'a pris).
    started_at     TIMESTAMPTZ NOT NULL,
    -- Fin du dernier passage termine, NULL tant qu'aucun n'a fini.
    finished_at    TIMESTAMPTZ,
    -- Messages effaces par le dernier passage termine.
    last_count     BIGINT NOT NULL DEFAULT 0,
    -- Code court du dernier echec (SQLSTATE ou 'timeout'), NULL si reussi.
    last_error     TEXT
);
