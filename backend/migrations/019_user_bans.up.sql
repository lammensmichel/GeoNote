-- =============================================================
-- Migration 019 : bannissement d'un compte (ticket #89).
-- Additive : une colonne vide, aucune donnée existante touchée.
--
-- banned_at = date du bannissement décidé dans l'outil de modération
-- (POST /api/v1/admin/reports/{id}, action « ban »). Un compte banni ne peut
-- plus se connecter ni publier ; ses notes sont masquées (is_hidden) au
-- moment du bannissement. NULL = compte normal. Lever un bannissement se
-- fait en SQL pour l'instant (banned_at = NULL, puis démasquer une à une les
-- notes voulues : rien ne distingue une note masquée par le bannissement d'une
-- note masquée avant par la modération).
-- =============================================================

ALTER TABLE users ADD COLUMN IF NOT EXISTS banned_at TIMESTAMPTZ;
