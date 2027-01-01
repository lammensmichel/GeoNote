package model

import "time"

// AdminReport: one reported note with its open reports (GET
// /api/v1/admin/reports, #89). Never the author's e-mail, never a position,
// never who reported.
type AdminReport struct {
	MessageID   string     `json:"message_id"`
	Content     string     `json:"content"` // real text, mysteries too: needed to judge
	MessageType string     `json:"message_type"`
	Visibility  string     `json:"visibility"`
	Hidden      bool       `json:"hidden"`
	CreatedAt   time.Time  `json:"created_at"`
	ExpiresAt   *time.Time `json:"expires_at"`
	AuthorID    string     `json:"author_id"`
	Author      string     `json:"author_username"`
	// Reports: open (not yet handled) reports of this note.
	Reports      int            `json:"reports"`
	Reasons      map[string]int `json:"reasons"`
	Descriptions []string       `json:"descriptions"` // the 5 latest non-empty ones
	LastReportAt time.Time      `json:"last_report_at"`
	// Urgent: a « harassment » report (threats, harassment) or a text the word
	// filter refuses today (note written before #88). Listed first.
	Urgent bool `json:"urgent"`
}

// Moderation actions on a reported note (POST /api/v1/admin/reports/{id}).
const (
	ModerationKeep   = "keep"   // shown again, reports handled
	ModerationHide   = "hide"   // hidden, reports handled
	ModerationDelete = "delete" // erased with its interactions and reports
	// ModerationBan: the author is banned (users.banned_at, #89): sign-in and
	// publication refused, all their notes hidden, their open reports handled.
	ModerationBan = "ban"
)

// ModerationActionRequest is the body of POST /api/v1/admin/reports/{id}.
type ModerationActionRequest struct {
	Action string `json:"action"`
}

func (r ModerationActionRequest) Validate() map[string]string {
	switch r.Action {
	case ModerationKeep, ModerationHide, ModerationDelete, ModerationBan:
		return nil
	}
	return map[string]string{"action": "keep, hide, delete ou ban"}
}
