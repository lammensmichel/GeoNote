package repository

import (
	"context"
	"fmt"

	"github.com/jackc/pgx/v5/pgxpool"
)

// MinRetentionDays is the shortest wait allowed between a message's expiry
// and its erasure: the privacy policy promises 30 days (ticket #4).
const MinRetentionDays = 30

// purgeExpiredBatchSQL erases at most $2 messages expired for more than $1
// days, oldest first (partial index idx_messages_expires_at). Interactions,
// reactions, unlocks, reports and a sponsored_campaigns row pointing at
// them go with them (ON DELETE CASCADE), as the privacy policy promises
// with no exception. Never touched: messages without expires_at (starter
// content, mysteries). $3 = NULL in production; tests pass their own user
// ids so they never erase data of other tests. SKIP LOCKED: a row being
// edited by the API is left for the next run.
const purgeExpiredBatchSQL = `
DELETE FROM messages
WHERE id IN (
    SELECT m.id FROM messages m
    WHERE m.expires_at IS NOT NULL
      AND m.expires_at < NOW() - make_interval(days => $1)
      AND ($3::uuid[] IS NULL OR m.user_id = ANY($3::uuid[]))
    ORDER BY m.expires_at
    LIMIT $2
    FOR UPDATE SKIP LOCKED
)`

const countExpiredSQL = `
SELECT count(*) FROM messages m
WHERE m.expires_at IS NOT NULL
  AND m.expires_at < NOW() - make_interval(days => $1)
  AND ($2::uuid[] IS NULL OR m.user_id = ANY($2::uuid[]))`

// CheckRetention refuses a retention shorter than the promised 30 days and
// a batch size outside 1..5000.
func CheckRetention(days, batch int) error {
	if days < MinRetentionDays {
		return fmt.Errorf("days = %d : au moins %d jours", days, MinRetentionDays)
	}
	if batch < 1 || batch > 5000 {
		return fmt.Errorf("batch = %d : entre 1 et 5000", batch)
	}
	return nil
}

// PurgeExpiredMessages erases, in batches of `batch` (one short statement
// each, so locks stay brief), every message expired for more than `days`
// days. It stops when a batch is not full, or after maxBatches batches
// (the rest waits for the next run). Returns how many messages were erased
// and whether the run stopped on the batch limit with a full last batch
// (more may be left).
func PurgeExpiredMessages(ctx context.Context, pool *pgxpool.Pool, days, batch, maxBatches int) (int64, bool, error) {
	return purgeExpired(ctx, pool, days, batch, maxBatches, nil)
}

func purgeExpired(ctx context.Context, pool *pgxpool.Pool, days, batch, maxBatches int, onlyUsers []string) (int64, bool, error) {
	if err := CheckRetention(days, batch); err != nil {
		return 0, false, err
	}
	var total int64
	for i := 0; i < maxBatches; i++ {
		tag, err := pool.Exec(ctx, purgeExpiredBatchSQL, days, batch, onlyUsers)
		if err != nil {
			return total, false, err
		}
		total += tag.RowsAffected()
		if tag.RowsAffected() < int64(batch) {
			return total, false, nil
		}
	}
	return total, true, nil
}

// CountExpiredMessages returns how many messages PurgeExpiredMessages would
// erase now (dry run).
func CountExpiredMessages(ctx context.Context, pool *pgxpool.Pool, days int) (int64, error) {
	return countExpired(ctx, pool, days, nil)
}

func countExpired(ctx context.Context, pool *pgxpool.Pool, days int, onlyUsers []string) (int64, error) {
	if err := CheckRetention(days, 1); err != nil {
		return 0, err
	}
	var n int64
	err := pool.QueryRow(ctx, countExpiredSQL, days, onlyUsers).Scan(&n)
	return n, err
}
