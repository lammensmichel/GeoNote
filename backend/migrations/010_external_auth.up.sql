-- 010 : connexion externe via Firebase Authentication (Google d'abord,
-- Apple et Facebook ensuite). POST /api/v1/auth/firebase.
-- firebase_uid : identifiant Firebase du compte (NULL = jamais connecte par
-- un fournisseur externe). Un meme uid ne peut etre lie qu'a un seul compte.
-- auth_provider : comment le compte a ete cree ('email', 'google.com', ...).
-- Les comptes crees par Google ont password_hash = '' : la connexion par
-- mot de passe les refuse (voir AuthService.Login).
ALTER TABLE users ADD COLUMN IF NOT EXISTS firebase_uid TEXT UNIQUE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS auth_provider TEXT NOT NULL DEFAULT 'email';
