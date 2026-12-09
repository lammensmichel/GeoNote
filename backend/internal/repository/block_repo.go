package repository

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
)

// BlockedUser is one entry of "people I blocked".
type BlockedUser struct {
	ID        string    `json:"id"`
	Username  string    `json:"username"`
	BlockedAt time.Time `json:"blocked_at"`
}

// maxBlockedListed caps GET /me/blocks (nobody blocks thousands of people;
// the cap only protects the server).
const maxBlockedListed = 500

// blockedBetween returns a SQL condition that is true when the users given
// by the two SQL expressions blocked each other, in either direction. With a
// NULL viewer (not signed in) it is always false.
func blockedBetween(viewer, author string) string {
	return fmt.Sprintf(`EXISTS (SELECT 1 FROM user_blocks b
		WHERE (b.blocker_id = %[1]s AND b.blocked_id = %[2]s)
		   OR (b.blocker_id = %[2]s AND b.blocked_id = %[1]s))`, viewer, author)
}

// nullableUUID turns "" (not signed in) into SQL NULL.
func nullableUUID(id string) interface{} {
	if id == "" {
		return nil
	}
	return id
}

type BlockRepo struct {
	pool *pgxpool.Pool
}

func NewBlockRepo(pool *pgxpool.Pool) *BlockRepo {
	return &BlockRepo{pool: pool}
}

// BlockedWithAuthor reports whether userID and the author of messageID
// blocked each other. An unknown message is reported as not blocked (the
// write that follows fails on its own).
func (r *BlockRepo) BlockedWithAuthor(ctx context.Context, messageID, userID string) (bool, error) {
	var blocked bool
	err := r.pool.QueryRow(ctx,
		`SELECT EXISTS (SELECT 1 FROM messages m WHERE m.id = $1 AND `+blockedBetween("$2::uuid", "m.user_id")+`)`,
		messageID, userID).Scan(&blocked)
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "22P02" {
		return false, nil
	}
	return blocked, err
}

// Block records that blockerID blocked blockedID. Blocking twice is not an
// error. Returns ErrNotFound if blockedID is not an existing user.
func (r *BlockRepo) Block(ctx context.Context, blockerID, blockedID string) error {
	_, err := r.pool.Exec(ctx,
		`INSERT INTO user_blocks (blocker_id, blocked_id) VALUES ($1, $2)
		 ON CONFLICT DO NOTHING`, blockerID, blockedID)
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && (pgErr.Code == "23503" || pgErr.Code == "22P02") {
		// foreign_key_violation (unknown user) / invalid_text_representation (not a UUID)
		return ErrNotFound
	}
	return err
}

// Unblock removes the block. Unblocking someone not blocked is not an error.
func (r *BlockRepo) Unblock(ctx context.Context, blockerID, blockedID string) error {
	_, err := r.pool.Exec(ctx,
		`DELETE FROM user_blocks WHERE blocker_id = $1 AND blocked_id = $2`, blockerID, blockedID)
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "22P02" {
		return nil // not a UUID: nothing to unblock
	}
	return err
}

// ListBlocked lists the users blockerID blocked, most recent first.
func (r *BlockRepo) ListBlocked(ctx context.Context, blockerID string) ([]BlockedUser, error) {
	rows, err := r.pool.Query(ctx,
		`SELECT u.id, u.username, b.created_at
		 FROM user_blocks b JOIN users u ON u.id = b.blocked_id
		 WHERE b.blocker_id = $1
		 ORDER BY b.created_at DESC
		 LIMIT $2`, blockerID, maxBlockedListed)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	users := []BlockedUser{}
	for rows.Next() {
		var u BlockedUser
		if err := rows.Scan(&u.ID, &u.Username, &u.BlockedAt); err != nil {
			return nil, err
		}
		users = append(users, u)
	}
	return users, rows.Err()
}

// BlockedAmong returns, among others, the users that userID blocked or who
// blocked userID. Used to keep the ads of a blocked author away from the
// caller (the sponsored notes come from a shared list, not from a query that
// already hides blocked authors). Both lookups use an index (primary key and
// idx_user_blocks_blocked).
func (r *BlockRepo) BlockedAmong(ctx context.Context, userID string, others []string) (map[string]bool, error) {
	out := make(map[string]bool)
	if userID == "" || len(others) == 0 {
		return out, nil
	}
	rows, err := r.pool.Query(ctx,
		`SELECT blocked_id FROM user_blocks WHERE blocker_id = $1 AND blocked_id = ANY($2::uuid[])
		 UNION
		 SELECT blocker_id FROM user_blocks WHERE blocked_id = $1 AND blocker_id = ANY($2::uuid[])`,
		userID, others)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	for rows.Next() {
		var id string
		if err := rows.Scan(&id); err != nil {
			return nil, err
		}
		out[id] = true
	}
	return out, rows.Err()
}
