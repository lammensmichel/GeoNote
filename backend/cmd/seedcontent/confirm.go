package main

import (
	"bufio"
	"errors"
	"fmt"
	"io"
	"strings"
)

var (
	errCancelled = errors.New("import annule : rien n'a ete ecrit")
	errNoAnswer  = errors.New("pas de reponse (pas de terminal ?) : rien n'a ete ecrit. Relancez avec -yes si c'est voulu")
)

// confirm asks before writing and returns nil only for "o" or "oui".
// Anything else cancels, an empty line included. Without a complete line
// (script, CI, closed terminal) it fails instead of guessing: -yes is the
// explicit way to skip the question.
func confirm(in io.Reader, out io.Writer, question string) error {
	fmt.Fprintf(out, "%s [o/N] ", question)
	answer, err := bufio.NewReader(in).ReadString('\n')
	if err != nil {
		fmt.Fprintln(out)
		return errNoAnswer
	}
	switch strings.ToLower(strings.TrimSpace(answer)) {
	case "o", "oui":
		return nil
	}
	return errCancelled
}
