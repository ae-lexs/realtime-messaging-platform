package errmap_test

// TestErrorCatalogueMatchesErrmap ties docs/ERROR_CATALOGUE.md to the code
// (#44, D2 b; ticket #73). Error names were written by hand in about twelve
// documents and three code maps, and drifted on every row. The catalogue is
// now the one table of error names, and this test turns any future drift into
// a red run: a catalogue row that disagrees with what the mappers return, or a
// domain Err* variable with no row, fails it.
//
// The test reads behaviour, not the mapping tables: each row is checked
// against errmap.ToGRPCStatus, errmap.ToHTTPError, errmap.ToWebSocketClose and
// domain.IsRetryable, so a table entry that a function ignores still counts as
// drift.

import (
	"bufio"
	"context"
	"errors"
	"go/ast"
	"go/parser"
	"go/token"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"testing"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/aelexs/realtime-messaging-platform/internal/domain"
	"github.com/aelexs/realtime-messaging-platform/internal/errmap"
)

const (
	cataloguePath    = "../../docs/ERROR_CATALOGUE.md"
	domainErrorsPath = "../domain/errors.go"

	// otherErrorRow is the catalogue row for any error no mapping matches.
	otherErrorRow = "(any other error)"
)

// catalogueColumns is the exact header of the catalogue table. The parser
// refuses a table with any other header, so a renamed or reordered column
// fails loudly instead of comparing the wrong cells.
var catalogueColumns = []string{
	"Domain error", "gRPC code", "HTTP status", "REST code",
	"WebSocket close", "WebSocket reason", "Retry",
}

// unmappedColumns is the header of the table of domain errors that are never
// mapped on their own.
var unmappedColumns = []string{"Domain error", "Why it has no row"}

// domainErrors names every domain error the catalogue can refer to. Go can't
// look a package variable up by name, so the names are listed here; the test
// checks this list against internal/domain/errors.go, so a new Err* variable
// that is missing here fails too.
var domainErrors = map[string]error{
	"ErrEmptyID":              domain.ErrEmptyID,
	"ErrInvalidID":            domain.ErrInvalidID,
	"ErrNotFound":             domain.ErrNotFound,
	"ErrAlreadyExists":        domain.ErrAlreadyExists,
	"ErrUnauthorized":         domain.ErrUnauthorized,
	"ErrForbidden":            domain.ErrForbidden,
	"ErrNotMember":            domain.ErrNotMember,
	"ErrInvalidInput":         domain.ErrInvalidInput,
	"ErrMessageTooLarge":      domain.ErrMessageTooLarge,
	"ErrInvalidContentType":   domain.ErrInvalidContentType,
	"ErrInvalidOperation":     domain.ErrInvalidOperation,
	"ErrChatFull":             domain.ErrChatFull,
	"ErrAlreadyMember":        domain.ErrAlreadyMember,
	"ErrIdempotencyKeyReused": domain.ErrIdempotencyKeyReused,
	"ErrIdempotentReplay":     domain.ErrIdempotentReplay,
	"ErrRateLimited":          domain.ErrRateLimited,
	"ErrUnavailable":          domain.ErrUnavailable,
	"ErrSlowConsumer":         domain.ErrSlowConsumer,
	"ErrDuplicateMessage":     domain.ErrDuplicateMessage,
	"ErrInvalidOTP":           domain.ErrInvalidOTP,
	"ErrOTPExpired":           domain.ErrOTPExpired,
	"ErrDeviceMismatch":       domain.ErrDeviceMismatch,
	"ErrInvalidRefreshToken":  domain.ErrInvalidRefreshToken,
	"ErrRefreshTokenReuse":    domain.ErrRefreshTokenReuse,
	"ErrSessionExpired":       domain.ErrSessionExpired,
	"ErrSessionRevoked":       domain.ErrSessionRevoked,
	"ErrMaxSessionsExceeded":  domain.ErrMaxSessionsExceeded,
	"ErrPhoneRateLimited":     domain.ErrPhoneRateLimited,
	"ErrIPRateLimited":        domain.ErrIPRateLimited,
	"ErrInvalidPhoneNumber":   domain.ErrInvalidPhoneNumber,
	"ErrConfigRequired":       domain.ErrConfigRequired,
}

func TestErrorCatalogueMatchesErrmap(t *testing.T) {
	rows, unmapped := readCatalogue(t, cataloguePath)
	declared := declaredDomainErrors(t, domainErrorsPath)

	t.Run("domainErrors lists every Err variable in errors.go", func(t *testing.T) {
		assert.ElementsMatch(t, declared, sortedKeys(domainErrors),
			"internal/domain/errors.go and this test's domainErrors list differ")
	})

	t.Run("every domain error has exactly one row or is listed as unmapped", func(t *testing.T) {
		for _, name := range declared {
			_, inRows := rows[name]
			_, inUnmapped := unmapped[name]
			assert.True(t, inRows != inUnmapped,
				"%s: needs exactly one entry, in the catalogue table or the unmapped table (rows %v, unmapped %v)",
				name, inRows, inUnmapped)
		}
		for name := range rows {
			if name == otherErrorRow {
				continue
			}
			assert.Contains(t, domainErrors, name, "catalogue row %q names no domain error", name)
		}
		for name := range unmapped {
			assert.Contains(t, domainErrors, name, "unmapped row %q names no domain error", name)
		}
		assert.Contains(t, rows, otherErrorRow, "the catalogue needs a %q row", otherErrorRow)
	})

	// An error listed as never mapped on its own must behave as the fallback
	// row says. Without this, listing a mapped error there (or giving
	// ErrConfigRequired a mapping later) would skip every behaviour check.
	for name := range unmapped {
		t.Run("unmapped/"+name, func(t *testing.T) {
			err := domainErrors[name]
			require.NotNil(t, err)
			assert.Equal(t, rows[otherErrorRow], mappedRow(err),
				"%s is listed as never mapped on its own, so it must map as %q", name, otherErrorRow)
		})
	}

	for name, want := range rows {
		err := domainErrors[name]
		if name == otherErrorRow {
			err = errors.New("an error no mapping matches")
		}
		t.Run(name, func(t *testing.T) {
			require.NotNil(t, err)
			got := mappedRow(err)
			assert.Equal(t, want, got, "catalogue row %s disagrees with the mappers", name)
		})
	}
}

// catalogueRow is one row of the catalogue, as cells, after backticks are
// stripped. It is compared whole, so a failure shows every differing cell.
type catalogueRow struct {
	GRPCCode        string
	HTTPStatus      string
	RESTCode        string
	WebSocketClose  string
	WebSocketReason string
	Retry           string
}

// mappedRow is what the code returns for err, in the catalogue's notation.
func mappedRow(err error) catalogueRow {
	httpErr := errmap.ToHTTPError(err)
	ws := errmap.ToWebSocketClose(err)
	retry := "no"
	if domain.IsRetryable(err) {
		retry = "yes"
	}
	return catalogueRow{
		GRPCCode:        grpcCodeName(errmap.ToGRPCStatus(context.Background(), err).Code().String()),
		HTTPStatus:      strconv.Itoa(httpErr.StatusCode),
		RESTCode:        httpErr.Code,
		WebSocketClose:  strconv.Itoa(ws.Code),
		WebSocketReason: ws.Reason,
		Retry:           retry,
	}
}

var camelBoundary = regexp.MustCompile(`([a-z])([A-Z])`)

// grpcCodeName turns Go's codes.Code name (PermissionDenied) into the
// canonical gRPC status name (PERMISSION_DENIED) the catalogue uses.
func grpcCodeName(goName string) string {
	return strings.ToUpper(camelBoundary.ReplaceAllString(goName, "${1}_${2}"))
}

// readCatalogue parses the two tables of the catalogue file: the catalogue
// itself and the domain errors never mapped on their own.
func readCatalogue(t *testing.T, path string) (map[string]catalogueRow, map[string]string) {
	t.Helper()
	f, err := os.Open(filepath.Clean(path))
	require.NoError(t, err, "the error catalogue must exist at docs/ERROR_CATALOGUE.md")
	defer func() { _ = f.Close() }()

	var lines []string
	sc := bufio.NewScanner(f)
	for sc.Scan() {
		lines = append(lines, sc.Text())
	}
	require.NoError(t, sc.Err())

	rows := map[string]catalogueRow{}
	for _, cells := range tableRows(t, lines, catalogueColumns) {
		name := cells[0]
		_, dup := rows[name]
		require.False(t, dup, "catalogue: duplicate row %s", name)
		rows[name] = catalogueRow{
			GRPCCode:        cells[1],
			HTTPStatus:      cells[2],
			RESTCode:        cells[3],
			WebSocketClose:  cells[4],
			WebSocketReason: cells[5],
			Retry:           cells[6],
		}
	}
	unmapped := map[string]string{}
	for _, cells := range tableRows(t, lines, unmappedColumns) {
		_, dup := unmapped[cells[0]]
		require.False(t, dup, "unmapped table: duplicate row %s", cells[0])
		unmapped[cells[0]] = cells[1]
	}
	return rows, unmapped
}

// tableRows returns the body rows of the one Markdown table whose header is
// exactly header, each as trimmed cells without backticks.
func tableRows(t *testing.T, lines []string, header []string) [][]string {
	t.Helper()
	start := -1
	for i, l := range lines {
		if strings.HasPrefix(l, "|") && equalCells(splitRow(l), header) {
			require.Equal(t, -1, start, "two tables with the header %v", header)
			start = i
		}
	}
	require.NotEqual(t, -1, start, "no table with the header %v", header)
	require.Greater(t, len(lines), start+1, "table %v has no separator row", header)

	var out [][]string
	for _, l := range lines[start+2:] {
		if !strings.HasPrefix(l, "|") {
			break
		}
		cells := splitRow(l)
		require.Len(t, cells, len(header), "row %q: want %d cells", l, len(header))
		out = append(out, cells)
	}
	require.NotEmpty(t, out, "table %v has no rows", header)
	return out
}

func splitRow(line string) []string {
	parts := strings.Split(strings.Trim(strings.TrimSpace(line), "|"), "|")
	cells := make([]string, len(parts))
	for i, p := range parts {
		cells[i] = strings.Trim(strings.TrimSpace(p), "`")
	}
	return cells
}

func equalCells(a, b []string) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}

// declaredDomainErrors returns the name of every package-level Err* variable
// declared in the domain errors file, sorted.
func declaredDomainErrors(t *testing.T, path string) []string {
	t.Helper()
	file, err := parser.ParseFile(token.NewFileSet(), filepath.Clean(path), nil, 0)
	require.NoError(t, err)
	var names []string
	for _, decl := range file.Decls {
		gen, ok := decl.(*ast.GenDecl)
		if !ok || gen.Tok != token.VAR {
			continue
		}
		for _, spec := range gen.Specs {
			for _, ident := range spec.(*ast.ValueSpec).Names {
				if strings.HasPrefix(ident.Name, "Err") {
					names = append(names, ident.Name)
				}
			}
		}
	}
	require.NotEmpty(t, names, "no Err* variables found in %s", path)
	sort.Strings(names)
	return names
}

func sortedKeys(m map[string]error) []string {
	keys := make([]string, 0, len(m))
	for k := range m {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	return keys
}
