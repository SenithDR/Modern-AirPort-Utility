package setup

import (
	"bufio"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"runtime"
	"strings"
)

// UninstallOptions configures service, data, and binary removal.
type UninstallOptions struct {
	DataDir          string
	BinaryPath       string
	SystemScope      bool
	PurgeData        bool
	RemoveBinary     bool
	Yes              bool
	IsTTY            bool
	In               io.Reader
	Out              io.Writer
	UninstallService func(systemScope bool) error
}

// UninstallResult reports what was removed and any remaining manual steps.
type UninstallResult struct {
	ServiceRemoved bool
	DataPurged     bool
	BinaryRemoved  bool
	ManualSteps    []string
}

// RunUninstall stops and removes the OS background service, and optionally purges data and binary.
func RunUninstall(opts UninstallOptions) (*UninstallResult, error) {
	if opts.In == nil {
		opts.In = os.Stdin
	}
	if opts.Out == nil {
		opts.Out = os.Stdout
	}
	if !opts.IsTTY && !opts.Yes && (opts.PurgeData || opts.RemoveBinary) {
		return nil, errors.New("refusing to delete data or binary without confirmation; pass --yes to confirm non-interactive removal")
	}

	res := &UninstallResult{}
	reader := bufio.NewReader(opts.In)
	purgeData := opts.PurgeData
	removeBinary := opts.RemoveBinary

	fmt.Fprintln(opts.Out, "Tarmac Standalone Service Uninstall")
	fmt.Fprintln(opts.Out, "-----------------------------------")

	// Always stop and remove the registered OS background service first.
	if opts.UninstallService != nil {
		if err := opts.UninstallService(opts.SystemScope); err != nil {
			if !errors.Is(err, os.ErrNotExist) {
				fmt.Fprintf(opts.Out, "Service removal note: %v\n", err)
			}
		} else {
			res.ServiceRemoved = true
			fmt.Fprintln(opts.Out, "Background service registration removed.")
		}
	}

	if opts.IsTTY && !opts.Yes {
		if !purgeData && opts.DataDir != "" {
			ans := strings.ToLower(strings.TrimSpace(promptLine(
				reader,
				opts.Out,
				fmt.Sprintf("\nAlso delete all configuration, TLS certificates, backups, and logs in %s? [y/N]: ", opts.DataDir),
			)))
			purgeData = ans == "y" || ans == "yes"
		}
		if !removeBinary && opts.BinaryPath != "" {
			ans := strings.ToLower(strings.TrimSpace(promptLine(
				reader,
				opts.Out,
				fmt.Sprintf("Also delete the tarmac-service binary at %s? [y/N]: ", opts.BinaryPath),
			)))
			removeBinary = ans == "y" || ans == "yes"
		}
	}

	if purgeData && opts.DataDir != "" {
		cleanDir := filepath.Clean(opts.DataDir)
		if cleanDir == "/" || cleanDir == "." || cleanDir == filepath.VolumeName(cleanDir)+string(os.PathSeparator) {
			return res, fmt.Errorf("refusing to delete unsafe data directory path: %s", opts.DataDir)
		}
		if err := os.RemoveAll(cleanDir); err != nil {
			return res, fmt.Errorf("could not delete data directory %s: %w", cleanDir, err)
		}
		res.DataPurged = true
		fmt.Fprintf(opts.Out, "Data directory removed: %s\n", cleanDir)
	} else if opts.DataDir != "" {
		fmt.Fprintf(opts.Out, "Data directory preserved: %s\n", opts.DataDir)
	}

	if removeBinary && opts.BinaryPath != "" {
		if runtime.GOOS == "windows" {
			step := fmt.Sprintf("After this command exits, delete the binary manually: del \"%s\"", opts.BinaryPath)
			res.ManualSteps = append(res.ManualSteps, step)
			fmt.Fprintln(opts.Out, step)
		} else {
			if err := os.Remove(opts.BinaryPath); err != nil {
				if !errors.Is(err, os.ErrNotExist) {
					return res, fmt.Errorf("could not delete binary %s: %w", opts.BinaryPath, err)
				}
			} else {
				res.BinaryRemoved = true
				fmt.Fprintf(opts.Out, "Binary removed: %s\n", opts.BinaryPath)
			}
		}
	} else if opts.BinaryPath != "" {
		fmt.Fprintf(opts.Out, "Binary preserved: %s\n", opts.BinaryPath)
	}

	fmt.Fprintln(opts.Out, "\nUninstall complete.")
	return res, nil
}
