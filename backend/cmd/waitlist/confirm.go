package main

import (
	"bufio"
	"errors"
	"fmt"
	"io"
	"strings"
)

var (
	errCancelled = errors.New("annule : rien n'a ete efface")
	errNoAnswer  = errors.New("pas de reponse (pas de terminal ?) : rien n'a ete efface. Relancez avec -yes si c'est voulu")
)

// confirm asks before erasing and returns nil only for "o" or "oui".
// Anything else cancels, an empty line included; no complete line (script,
// closed terminal) fails instead of guessing.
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
