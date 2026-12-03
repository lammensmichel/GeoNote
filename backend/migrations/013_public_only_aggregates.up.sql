-- 013 : carte de chaleur, evenements et classement ne comptent que les
-- messages publics visibles (ticket #53).
-- Additive : CREATE OR REPLACE des 3 fonctions, memes parametres et memes
-- colonnes de retour. Aucune donnee n'est modifiee. Le code deja deploye
-- fonctionne avant comme apres cette migration.
--
-- Regle commune (la meme que la carte pour tout le monde, cf. #47) :
-- public, non masque par la moderation, capsule deja revelee.
-- Carte de chaleur et evenements : en plus, non expire.
-- Classement : les messages expires comptent encore (fenetre de 30 jours ;
-- un message standard expire apres 24 h). Il n'expose que des compteurs.
--
-- Ajout du pre-filtre par rectangle (index GIST), comme get_nearby_messages.

CREATE OR REPLACE FUNCTION get_heatmap(
    user_lat DOUBLE PRECISION,
    user_lng DOUBLE PRECISION,
    radius_meters INTEGER DEFAULT 1000
)
RETURNS TABLE (
    grid_lat DOUBLE PRECISION,
    grid_lng DOUBLE PRECISION,
    intensity INTEGER
) LANGUAGE plpgsql AS $$
DECLARE
    delta_lat DOUBLE PRECISION := (radius_meters::DOUBLE PRECISION / 111000.0) * 1.2;
    delta_lng DOUBLE PRECISION := (radius_meters::DOUBLE PRECISION / (111000.0 * COS(RADIANS(user_lat)))) * 1.2;
    user_point GEOMETRY := ST_SetSRID(ST_MakePoint(user_lng, user_lat), 4326);
BEGIN
    RETURN QUERY
    SELECT
        ROUND(ST_Y(m.location)::NUMERIC, 3)::DOUBLE PRECISION AS grid_lat,
        ROUND(ST_X(m.location)::NUMERIC, 3)::DOUBLE PRECISION AS grid_lng,
        COUNT(*)::INTEGER AS intensity
    FROM messages m
    WHERE
        m.location && ST_MakeEnvelope(
            user_lng - delta_lng, user_lat - delta_lat,
            user_lng + delta_lng, user_lat + delta_lat, 4326
        )
        AND ST_DWithin(m.location::geography, user_point::geography, radius_meters)
        AND m.visibility = 'public'
        AND m.is_hidden = false
        AND (m.expires_at IS NULL OR m.expires_at > NOW())
        AND (m.scheduled_at IS NULL OR m.scheduled_at <= NOW())
    GROUP BY 1, 2
    ORDER BY intensity DESC;
END;
$$;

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
        -- DISTINCT : un message a plusieurs hashtags donne plusieurs lignes
        -- apres UNNEST, il ne doit compter qu'une fois.
        COUNT(DISTINCT m.id)::BIGINT AS msg_count,
        COUNT(DISTINCT m.user_id)::BIGINT AS usr_count,
        MIN(m.created_at) AS first_msg,
        MAX(m.created_at) AS last_msg,
        -- Les hashtags d'un mystere viennent de son texte, cache tant qu'il
        -- n'est pas deverrouille : on ne les montre pas.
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
    GROUP BY 1, 2
    HAVING COUNT(DISTINCT m.id) >= 3 AND COUNT(DISTINCT m.user_id) >= 2
    ORDER BY msg_count DESC;
END;
$$;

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
    GROUP BY m.user_id, u.username
    ORDER BY score DESC
    LIMIT lim;
END;
$$;
