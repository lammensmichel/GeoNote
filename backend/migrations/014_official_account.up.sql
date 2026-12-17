-- 014 : compte officiel GeoNote et contenu de depart (ticket #10).
-- Additive : 2 colonnes avec valeur par defaut + CREATE OR REPLACE de 2
-- fonctions (memes parametres, memes colonnes de retour). Aucune donnee
-- existante n'est modifiee. Le code deja deploye fonctionne avant comme
-- apres cette migration.

-- Role d'un compte : 'user' (tout le monde) ou 'official' (compte GeoNote
-- qui publie le contenu de depart). Le role se donne a la main en SQL
-- (docs/contenu-depart.md), jamais par l'API.
ALTER TABLE users ADD COLUMN IF NOT EXISTS role VARCHAR(20) NOT NULL DEFAULT 'user';
ALTER TABLE users DROP CONSTRAINT IF EXISTS users_role_check;
ALTER TABLE users ADD CONSTRAINT users_role_check CHECK (role IN ('user', 'official'));
CREATE INDEX IF NOT EXISTS idx_users_official ON users (id) WHERE role = 'official';

-- Accroche d'un message mystere : visible avant le deverrouillage (le texte,
-- lui, reste cache). Remplie par l'import du contenu de depart ; l'affichage
-- dans l'API et l'appli viendra dans une PR suivante.
ALTER TABLE messages ADD COLUMN IF NOT EXISTS teaser VARCHAR(120);

-- Evenements : le contenu de depart est importe d'un coup, au meme endroit.
-- Il ne doit pas fabriquer un faux « evenement en direct » avec un seul
-- utilisateur reel : les messages officiels ne comptent pas. Le reste est
-- identique a 013.
CREATE OR REPLACE FUNCTION detect_events(
    user_lat DOUBLE PRECISION,
    user_lng DOUBLE PRECISION,
    radius_meters INTEGER DEFAULT 5000
)
RETURNS TABLE (
    grid_lat DOUBLE PRECISION,
    grid_lng DOUBLE PRECISION,
    message_count BIGINT,
    user_count BIGINT,
    first_message_at TIMESTAMPTZ,
    last_message_at TIMESTAMPTZ,
    top_hashtags TEXT[]
) LANGUAGE plpgsql AS $$
DECLARE
    delta_lat DOUBLE PRECISION := (radius_meters::DOUBLE PRECISION / 111000.0) * 1.2;
    delta_lng DOUBLE PRECISION := (radius_meters::DOUBLE PRECISION / (111000.0 * COS(RADIANS(user_lat)))) * 1.2;
    user_point GEOMETRY := ST_SetSRID(ST_MakePoint(user_lng, user_lat), 4326);
BEGIN
    RETURN QUERY
    SELECT
        ROUND(ST_Y(m.location)::NUMERIC, 3)::DOUBLE PRECISION AS g_lat,
        ROUND(ST_X(m.location)::NUMERIC, 3)::DOUBLE PRECISION AS g_lng,
        COUNT(DISTINCT m.id)::BIGINT AS msg_count,
        COUNT(DISTINCT m.user_id)::BIGINT AS usr_count,
        MIN(m.created_at) AS first_msg,
        MAX(m.created_at) AS last_msg,
        (ARRAY_AGG(DISTINCT tag_val) FILTER (WHERE tag_val IS NOT NULL
                                           AND m.message_type <> 'mystery'))[1:5] AS top_tags
    FROM messages m
    LEFT JOIN LATERAL UNNEST(m.hashtags) AS tag_val ON true
    WHERE
        m.location && ST_MakeEnvelope(
            user_lng - delta_lng, user_lat - delta_lat,
            user_lng + delta_lng, user_lat + delta_lat, 4326
        )
        AND ST_DWithin(m.location::geography, user_point::geography, radius_meters)
        AND m.created_at > NOW() - INTERVAL '2 hours'
        AND m.visibility = 'public'
        AND m.is_hidden = false
        AND (m.expires_at IS NULL OR m.expires_at > NOW())
        AND (m.scheduled_at IS NULL OR m.scheduled_at <= NOW())
        AND NOT EXISTS (SELECT 1 FROM users ou WHERE ou.id = m.user_id AND ou.role = 'official')
    GROUP BY 1, 2
    HAVING COUNT(DISTINCT m.id) >= 3 AND COUNT(DISTINCT m.user_id) >= 2
    ORDER BY msg_count DESC;
END;
$$;

-- Classement : le compte officiel n'y apparait pas (ticket #10).
CREATE OR REPLACE FUNCTION get_leaderboard(
    user_lat DOUBLE PRECISION,
    user_lng DOUBLE PRECISION,
    radius_meters INTEGER DEFAULT 5000,
    lim INTEGER DEFAULT 20
)
RETURNS TABLE (
    user_id UUID,
    username VARCHAR,
    total_posts BIGINT,
    total_likes BIGINT,
    score BIGINT
) LANGUAGE plpgsql AS $$
DECLARE
    delta_lat DOUBLE PRECISION := (radius_meters::DOUBLE PRECISION / 111000.0) * 1.2;
    delta_lng DOUBLE PRECISION := (radius_meters::DOUBLE PRECISION / (111000.0 * COS(RADIANS(user_lat)))) * 1.2;
    user_point GEOMETRY := ST_SetSRID(ST_MakePoint(user_lng, user_lat), 4326);
BEGIN
    RETURN QUERY
    SELECT
        m.user_id,
        u.username,
        COUNT(*)::BIGINT AS total_posts,
        COALESCE(SUM(m.likes_count), 0)::BIGINT AS total_likes,
        (COUNT(*) * 10 + COALESCE(SUM(m.likes_count), 0) * 5)::BIGINT AS score
    FROM messages m
    JOIN users u ON m.user_id = u.id
    WHERE
        m.location && ST_MakeEnvelope(
            user_lng - delta_lng, user_lat - delta_lat,
            user_lng + delta_lng, user_lat + delta_lat, 4326
        )
        AND ST_DWithin(m.location::geography, user_point::geography, radius_meters)
        AND m.created_at > NOW() - INTERVAL '30 days'
        AND m.visibility = 'public'
        AND m.is_hidden = false
        AND (m.scheduled_at IS NULL OR m.scheduled_at <= NOW())
        AND u.role <> 'official'
    GROUP BY m.user_id, u.username
    ORDER BY score DESC
    LIMIT lim;
END;
$$;
