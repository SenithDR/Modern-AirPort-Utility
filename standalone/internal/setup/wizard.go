package setup

import (
	"bufio"
	"errors"
	"fmt"
	"io"
	"net"
	"os"
	"strconv"
	"strings"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/crypto"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/tlsutil"
	"golang.org/x/term"
)

// Options configures interactive first-run setup I/O and hooks.
type Options struct {
	DataDir      string
	ConfigPath   string
	In           io.Reader
	Out          io.Writer
	ReadPassword func(prompt string) (string, error)
	PortChecker  func(bindAddr string, port uint16) bool
	IsTTY        bool
	OnInstallSvc func(systemScope bool) error
}

// Result summarizes the outcome of an interactive setup run.
type Result struct {
	Config         *config.StandaloneServiceConfig
	ConfigPath     string
	WebURL         string
	InstallService bool
	Reconfigured   bool
}

// ErrNonInteractive indicates setup was invoked without an interactive terminal.
var ErrNonInteractive = errors.New("interactive setup requires a terminal; configure via environment variables or use browser setup mode")

// Run executes the interactive first-run configuration helper.
func Run(opts Options) (*Result, error) {
	if opts.In == nil {
		opts.In = os.Stdin
	}
	if opts.Out == nil {
		opts.Out = os.Stdout
	}
	if opts.PortChecker == nil {
		opts.PortChecker = IsPortAvailable
	}
	if opts.ReadPassword == nil {
		opts.ReadPassword = defaultReadPassword(opts.Out)
	}
	if !opts.IsTTY {
		return nil, ErrNonInteractive
	}

	cfgPath := opts.ConfigPath
	if cfgPath == "" {
		cfgPath = config.ConfigPath(opts.DataDir)
	}
	cfg, existed, err := config.Load(cfgPath, opts.DataDir)
	if err != nil {
		cfg = config.DefaultConfig(opts.DataDir)
		existed = false
	}

	reader := bufio.NewReader(opts.In)
	fmt.Fprintln(opts.Out, "Tarmac Standalone Service Setup")
	fmt.Fprintln(opts.Out, "-------------------------------")
	if existed {
		fmt.Fprintln(opts.Out, "Existing configuration found. Known devices, backups, and logs will be preserved.")
	}

	// Step 1: Network exposure
	fmt.Fprintf(opts.Out, "\nNetwork exposure:\n  1) Local network access (0.0.0.0)\n  2) Localhost only (127.0.0.1)\n")
	choice := promptLine(reader, opts.Out, "Select exposure [1]: ")
	if strings.TrimSpace(choice) == "2" {
		cfg.BindAddress = config.LocalhostBindAddress
	} else {
		cfg.BindAddress = config.DefaultBindAddress
	}

	// Step 2: Port availability check loop
	targetPort := cfg.Port
	if targetPort == 0 {
		targetPort = config.DefaultPort
	}
	for {
		if opts.PortChecker(cfg.BindAddress, targetPort) {
			prompt := fmt.Sprintf("\nPort %d is available. Press Enter to use %d, or enter another port (%d-%d): ", targetPort, targetPort, config.MinPort, config.MaxPort)
			ans := strings.TrimSpace(promptLine(reader, opts.Out, prompt))
			if ans == "" {
				cfg.Port = targetPort
				break
			}
			n, perr := strconv.Atoi(ans)
			if perr != nil {
				fmt.Fprintln(opts.Out, "Please enter a valid port number.")
				continue
			}
			validated, verr := ValidatePort(n)
			if verr != nil {
				fmt.Fprintf(opts.Out, "%v\n", verr)
				continue
			}
			targetPort = validated
			if opts.PortChecker(cfg.BindAddress, targetPort) {
				cfg.Port = targetPort
				break
			}
			fmt.Fprintf(opts.Out, "Port %d is currently in use. Please choose another port.\n", targetPort)
			continue
		}

		fmt.Fprintf(opts.Out, "\nPort %d is already in use by another process.\n", targetPort)
		ans := strings.TrimSpace(promptLine(reader, opts.Out, fmt.Sprintf("Enter an alternative port (%d-%d): ", config.MinPort, config.MaxPort)))
		n, perr := strconv.Atoi(ans)
		if perr != nil {
			fmt.Fprintln(opts.Out, "Please enter a valid port number.")
			continue
		}
		validated, verr := ValidatePort(n)
		if verr != nil {
			fmt.Fprintf(opts.Out, "%v\n", verr)
			continue
		}
		targetPort = validated
	}

	// Step 3: Web UI password (masked input, >=8 chars, confirmed)
	updatePassword := true
	if existed && cfg.HasWebPassword() {
		ans := strings.ToLower(strings.TrimSpace(promptLine(reader, opts.Out, "\nKeep existing Web UI password? [Y/n]: ")))
		if ans == "" || ans == "y" || ans == "yes" {
			updatePassword = false
		}
	}
	if updatePassword {
		for {
			pw, err := opts.ReadPassword("\nSet Web UI login password (minimum 8 characters): ")
			if err != nil {
				return nil, fmt.Errorf("could not read password: %w", err)
			}
			confirm, err := opts.ReadPassword("Confirm Web UI login password: ")
			if err != nil {
				return nil, fmt.Errorf("could not read password confirmation: %w", err)
			}
			if err := crypto.ValidatePasswordPair(pw, confirm); err != nil {
				fmt.Fprintf(opts.Out, "Password rejected: %v. Please try again.\n", err)
				continue
			}
			hash, salt, err := crypto.HashPassword(pw)
			if err != nil {
				return nil, err
			}
			cfg.WebPasswordHash = hash
			cfg.WebPasswordSalt = salt
			break
		}
	}

	// Step 4: TLS mode
	fmt.Fprintln(opts.Out, "\nHTTPS / TLS mode:")
	fmt.Fprintln(opts.Out, "  1) Automatic self-signed certificate (recommended)")
	fmt.Fprintln(opts.Out, "  2) Custom PEM certificate and private key")
	fmt.Fprintln(opts.Out, "  3) Plain HTTP (only use behind a TLS-terminating reverse proxy or on localhost)")
	tlsChoice := strings.TrimSpace(promptLine(reader, opts.Out, "Select TLS mode [1]: "))
	switch tlsChoice {
	case "2":
		for {
			certPath := strings.TrimSpace(promptLine(reader, opts.Out, "Path to PEM certificate file: "))
			keyPath := strings.TrimSpace(promptLine(reader, opts.Out, "Path to PEM private key file: "))
			if _, _, err := tlsutil.LoadAndValidateCustom(certPath, keyPath); err != nil {
				fmt.Fprintf(opts.Out, "TLS validation failed: %v\n", err)
				continue
			}
			cfg.TLSMode = config.TLSModeCustom
			cfg.TLSCertPath = certPath
			cfg.TLSKeyPath = keyPath
			break
		}
	case "3":
		fmt.Fprintln(opts.Out, "Warning: Plain HTTP does not encrypt traffic. Use only behind a TLS-terminating reverse proxy or on localhost.")
		cfg.TLSMode = config.TLSModeHTTP
		cfg.TLSCertPath = ""
		cfg.TLSKeyPath = ""
	default:
		cfg.TLSMode = config.TLSModeSelfSigned
		cfg.TLSCertPath = ""
		cfg.TLSKeyPath = ""
		if _, _, err := tlsutil.LoadOrGenerateSelfSigned(config.TLSDir(cfg.DataDir)); err != nil {
			return nil, fmt.Errorf("failed to generate self-signed certificate: %w", err)
		}
	}

	if err := config.Save(cfgPath, cfg); err != nil {
		return nil, err
	}

	scheme := "https"
	if cfg.TLSMode == config.TLSModeHTTP {
		scheme = "http"
	}
	host := "localhost"
	if cfg.BindAddress == config.LocalhostBindAddress {
		host = "127.0.0.1"
	}
	webURL := fmt.Sprintf("%s://%s:%d", scheme, host, cfg.Port)
	lanURLs := localAccessURLs(scheme, cfg.BindAddress, cfg.Port)

	fmt.Fprintf(opts.Out, "\nConfiguration saved to %s\n", cfgPath)

	installSvc := false
	ans := strings.ToLower(strings.TrimSpace(promptLine(reader, opts.Out, "\nInstall and start Tarmac as a background service? [y/N]: ")))
	if ans == "y" || ans == "yes" {
		installSvc = true
		if opts.OnInstallSvc != nil {
			if err := opts.OnInstallSvc(false); err != nil {
				fmt.Fprintf(opts.Out, "Service installation note: %v\n", err)
			} else {
				fmt.Fprintln(opts.Out, "\nSetup verified and service started.")
			}
		}
	}

	fmt.Fprintf(opts.Out, "\nOpen Tarmac at: %s\n", formatTerminalLink(webURL, opts.IsTTY))
	for _, u := range lanURLs {
		fmt.Fprintf(opts.Out, "Or on your LAN: %s\n", formatTerminalLink(u, opts.IsTTY))
	}

	return &Result{
		Config:         cfg,
		ConfigPath:     cfgPath,
		WebURL:         webURL,
		InstallService: installSvc,
		Reconfigured:   existed,
	}, nil
}

// formatTerminalLink wraps URL in an OSC 8 terminal hyperlink when writing to an interactive TTY.
func formatTerminalLink(url string, isTTY bool) string {
	if !isTTY {
		return url
	}
	return fmt.Sprintf("\x1b]8;;%s\x1b\\%s\x1b]8;;\x1b\\", url, url)
}

func localAccessURLs(scheme, bindAddr string, port uint16) []string {
	if bindAddr == config.LocalhostBindAddress {
		return nil
	}
	addrs, err := net.InterfaceAddrs()
	if err != nil {
		return nil
	}
	var urls []string
	for _, a := range addrs {
		ipNet, ok := a.(*net.IPNet)
		if !ok || ipNet.IP.IsLoopback() {
			continue
		}
		if ip4 := ipNet.IP.To4(); ip4 != nil {
			urls = append(urls, fmt.Sprintf("%s://%s:%d", scheme, ip4.String(), port))
		}
	}
	return urls
}

func promptLine(r *bufio.Reader, w io.Writer, prompt string) string {
	fmt.Fprint(w, prompt)
	line, _ := r.ReadString('\n')
	return strings.TrimRight(line, "\r\n")
}

func defaultReadPassword(w io.Writer) func(string) (string, error) {
	return func(prompt string) (string, error) {
		fmt.Fprint(w, prompt)
		b, err := term.ReadPassword(int(os.Stdin.Fd()))
		fmt.Fprintln(w)
		if err != nil {
			return "", err
		}
		return string(b), nil
	}
}
