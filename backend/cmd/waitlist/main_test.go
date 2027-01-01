package main

import (
	"bytes"
	"errors"
	"strings"
	"testing"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

func TestCheckBase(t *testing.T) {
	for _, ok := range []string{"https://geo-note-pi.vercel.app", "https://api.geonote.be/", "http://localhost:3001"} {
		if err := checkBase(ok); err != nil {
			t.Errorf("checkBase(%q) = %v, want nil", ok, err)
		}
	}
	for _, bad := range []string{"", "geo-note-pi.vercel.app", "http://geo-note-pi.vercel.app",
		"https://geo-note-pi.vercel.app/api/v1", "https://a@b.be", "https://b.be?x=1", "ftp://b.be"} {
		if err := checkBase(bad); err == nil {
			t.Errorf("checkBase(%q) = nil, want an error", bad)
		}
	}
}

func TestWriteLinks(t *testing.T) {
	var buf bytes.Buffer
	entries := []repository.WaitlistEntry{
		{ID: "3F2504E0-4F89-41D3-9A0C-0305E82C3301", Email: "a@example.be", Locale: "nl", CreatedAt: time.Unix(100, 0)},
		{ID: "3f2504e0-4f89-41d3-9a0c-0305e82c3303", Email: "=1+1@example.be", Locale: "fr", CreatedAt: time.Unix(300, 0)},
		{ID: "3f2504e0-4f89-41d3-9a0c-0305e82c3302", Email: "b@example.be", Locale: "", CreatedAt: time.Unix(200, 0)},
		{ID: "3f2504e0-4f89-41d3-9a0c-0305e82c3304", Email: "+x@example.be", Locale: "fr"},
	}
	written, skipped, err := writeLinks(&buf, "https://api.example.be/", entries)
	if err != nil {
		t.Fatal(err)
	}
	if written != 2 || skipped != 2 {
		t.Errorf("written, skipped = %d, %d, want 2, 2", written, skipped)
	}
	if c := cutoff(entries); !c.Equal(time.Unix(300, 0)) {
		t.Errorf("cutoff = %v, want the latest sign-up (skipped ones included)", c)
	}
	want := "email,locale,unsubscribe_url\n" +
		"a@example.be,nl,https://api.example.be/api/v1/waitlist/unsubscribe?lang=nl&t=3f2504e0-4f89-41d3-9a0c-0305e82c3301\n" +
		"b@example.be,fr,https://api.example.be/api/v1/waitlist/unsubscribe?lang=fr&t=3f2504e0-4f89-41d3-9a0c-0305e82c3302\n"
	if buf.String() != want {
		t.Errorf("got\n%s\nwant\n%s", buf.String(), want)
	}
}

func TestConfirm(t *testing.T) {
	for in, want := range map[string]error{"o\n": nil, "OUI\n": nil, "\n": errCancelled, "non\n": errCancelled, "o": errNoAnswer, "": errNoAnswer} {
		var out bytes.Buffer
		if err := confirm(strings.NewReader(in), &out, "Effacer ?"); !errors.Is(err, want) {
			t.Errorf("confirm(%q) = %v, want %v", in, err, want)
		}
	}
}
