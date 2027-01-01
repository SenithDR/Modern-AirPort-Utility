package main

import (
	"context"
	"crypto/tls"
	"errors"
	"fmt"
	"net/http"
	"os"
	"os/signal"
	"runtime"
	"strings"
	"syscall"
	"time"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/crypto"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/logging"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/service"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/setup"
	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/web"
	"golang.org/x/term"
)

func main() {
	os.Exit(runCLI(os.Args[1:]))
}

func parseGlobalFlags(args []string) (command string, rest []string, dataDir string, cfgPath string, nonInteractive bool, systemScope bool, scopeExplicit bool, purgeData bool, removeBinary bool, yes bool) {
	var positional []string
	for i := 0; i < len(args); i++ {
		switch args[i] {
		case "--data-dir":
			if i+1 < len(args) {
				dataDir = args[i+1]
				i++
			}
		case "--config":
			if i+1 < len(args) {
				cfgPath = args[i+1]
				i++
			}
		case "--non-interactive":
			nonInteractive = true
		case "--system":
			systemScope = true
			scopeExplicit = true
		case "--user":
			systemScope = false
			scopeExplicit = true
		case "--purge-data":
			purgeData = true
		case "--remove-binary":
			removeBinary = true
		case "--yes", "-y":
			yes = true
		default:
			positional = append(positional, args[i])
		}
	}
	if len(positional) > 0 {
		command = positional[0]
		rest = positional[1:]
	} else {
		command = "run"
	}
	if !scopeExplicit {
		systemScope = runtime.GOOS == "windows" || os.Geteuid() == 0
	}
	if dataDir == "" {
		if envDir := strings.TrimSpace(os.Getenv("TARMAC_DATA_DIR")); envDir != "" {
			dataDir = envDir
		} else {
			dataDir = config.DefaultDataDir(systemScope)
		}
	}
	if cfgPath == "" {
		cfgPath = config.ConfigPath(dataDir)
	}
	return
}

func runCLI(args []string) int {
	cmd, rest, dataDir, cfgPath, nonInteractive, systemScope, _, purgeData, removeBinary, yes := parseGlobalFlags(args)
	isTTY := !nonInteractive && term.IsTerminal(int(os.Stdin.Fd()))

	switch cmd {
	case "version":
		fmt.Printf("tarmac-service %s (%s/%s)\n", config.Version, runtime.GOOS, runtime.GOARCH)
		return 0

	case "setup":
		exePath, _ := os.Executable()
		_, err := setup.Run(setup.Options{
			DataDir:    dataDir,
			ConfigPath: cfgPath,
			IsTTY:      isTTY,
			OnInstallSvc: func(sys bool) error {
				mgr := service.NewManager()
				_, err := mgr.Install(exePath, dataDir, sys)
				return err
			},
		})
		if err != nil {
			fmt.Fprintf(os.Stderr, "Setup error: %v\n", err)
			return 2
		}
		return 0

	case "reset-password":
		if !isTTY {
			fmt.Fprintln(os.Stderr, "Password reset requires an interactive terminal.")
			return 1
		}
		cfg, exists, err := config.Load(cfgPath, dataDir)
		if err != nil || !exists {
			fmt.Fprintln(os.Stderr, "No existing configuration found. Run 'tarmac-service setup' first.")
			return 2
		}
		pw, err := readMasked("New Web UI login password (minimum 8 characters): ")
		if err != nil {
			fmt.Fprintf(os.Stderr, "Could not read password: %v\n", err)
			return 1
		}
		confirm, err := readMasked("Confirm new Web UI login password: ")
		if err != nil {
			fmt.Fprintf(os.Stderr, "Could not read confirmation: %v\n", err)
			return 1
		}
		if err := crypto.ValidatePasswordPair(pw, confirm); err != nil {
			fmt.Fprintf(os.Stderr, "Password rejected: %v\n", err)
			return 2
		}
		hashHex, saltHex, err := crypto.HashPassword(pw)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Failed to hash password: %v\n", err)
			return 1
		}
		cfg.WebPasswordHash = hashHex
		cfg.WebPasswordSalt = saltHex
		if err := config.Save(cfgPath, cfg); err != nil {
			fmt.Fprintf(os.Stderr, "Failed to save configuration: %v\n", err)
			return 1
		}
		fmt.Println("Web UI password updated successfully.")
		return 0

	case "healthcheck":
		cfg, _, err := config.Load(cfgPath, dataDir)
		if err != nil {
			cfg = config.DefaultConfig(dataDir)
		}
		_ = config.ApplyEnvOverrides(cfg)
		scheme := "https"
		if cfg.TLSMode == config.TLSModeHTTP {
			scheme = "http"
		}
		url := fmt.Sprintf("%s://127.0.0.1:%d/health", scheme, cfg.Port)
		client := &http.Client{
			Timeout: 4 * time.Second,
			Transport: &http.Transport{
				TLSClientConfig: &tls.Config{InsecureSkipVerify: true},
			},
		}
		resp, err := client.Get(url)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Health check failed: %v\n", err)
			return 1
		}
		_ = resp.Body.Close()
		if resp.StatusCode != http.StatusOK {
			fmt.Fprintf(os.Stderr, "Health check returned status %d\n", resp.StatusCode)
			return 1
		}
		return 0

	case "service":
		return runServiceCommand(rest, dataDir, systemScope)

	case "uninstall":
		exePath, _ := os.Executable()
		mgr := service.NewManager()
		_, err := setup.RunUninstall(setup.UninstallOptions{
			DataDir:          dataDir,
			BinaryPath:       exePath,
			SystemScope:      systemScope,
			PurgeData:        purgeData,
			RemoveBinary:     removeBinary,
			Yes:              yes,
			IsTTY:            isTTY,
			UninstallService: mgr.Uninstall,
		})
		if err != nil {
			fmt.Fprintf(os.Stderr, "Uninstall failed: %v\n", err)
			return 1
		}
		return 0

	case "run":
		cfg, exists, err := config.Load(cfgPath, dataDir)
		if err != nil && exists {
			fmt.Fprintf(os.Stderr, "Invalid configuration: %v\n", err)
			return 2
		}
		if !exists && isTTY && os.Getenv("TARMAC_WEB_PASSWORD") == "" {
			exePath, _ := os.Executable()
			res, serr := setup.Run(setup.Options{
				DataDir:    dataDir,
				ConfigPath: cfgPath,
				IsTTY:      true,
				OnInstallSvc: func(sys bool) error {
					mgr := service.NewManager()
					_, err := mgr.Install(exePath, dataDir, sys)
					return err
				},
			})
			if serr != nil {
				fmt.Fprintf(os.Stderr, "Setup failed: %v\n", serr)
				return 2
			}
			cfg = res.Config
		}
		if err := config.ApplyEnvOverrides(cfg); err != nil {
			fmt.Fprintf(os.Stderr, "Configuration error: %v\n", err)
			return 2
		}

		logger := logging.New(config.LogsDir(cfg.DataDir), cfg.LogMaxAgeDays, cfg.LogMaxTotalBytes)
		router := web.NewRouter(cfg, cfgPath, logger)
		srv := web.NewServer(cfg, logger, router.Handler())
		router.AttachServer(srv)

		if _, err := srv.PrepareListener(); err != nil {
			fmt.Fprintf(os.Stderr, "Failed to start server: %v\n", err)
			if errors.Is(err, web.ErrPortInUse) {
				return 3
			}
			return 2
		}

		scheme := "https"
		if cfg.TLSMode == config.TLSModeHTTP {
			scheme = "http"
		}
		fmt.Printf("Tarmac standalone service %s listening on %s://%s:%d\n", config.Version, scheme, cfg.BindAddress, cfg.Port)
		if !cfg.HasWebPassword() {
			fmt.Println("No Web UI password is set yet. Locked first-run browser setup mode is active.")
		}

		sigCh := make(chan os.Signal, 1)
		signal.Notify(sigCh, os.Interrupt, syscall.SIGTERM)

		errCh := make(chan error, 1)
		go func() {
			errCh <- srv.Serve()
		}()

		select {
		case sig := <-sigCh:
			fmt.Printf("Received %s, shutting down gracefully...\n", sig)
			ctx, cancel := context.WithTimeout(context.Background(), 8*time.Second)
			defer cancel()
			_ = srv.Shutdown(ctx)
			_ = logger.Prune()
			return 0
		case err := <-errCh:
			if err != nil {
				logger.Error("web", "SERVE_ERROR", err.Error())
				fmt.Fprintf(os.Stderr, "Server stopped unexpectedly: %v\n", err)
				return 1
			}
			return 0
		}

	default:
		fmt.Fprintf(os.Stderr, "Unknown command: %s\n", cmd)
		fmt.Fprintln(os.Stderr, "Usage: tarmac-service [setup|run|service <install|start|stop|restart|status|uninstall>|uninstall|reset-password|healthcheck|version]")
		return 1
	}
}

func runServiceCommand(args []string, dataDir string, systemScope bool) int {
	if len(args) == 0 {
		fmt.Fprintln(os.Stderr, "Usage: tarmac-service service <install|start|stop|restart|status|uninstall> [--system|--user]")
		return 1
	}
	mgr := service.NewManager()
	exePath, _ := os.Executable()
	action := args[0]

	switch action {
	case "install":
		st, err := mgr.Install(exePath, dataDir, systemScope)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Service install failed: %v\n", err)
			if strings.Contains(strings.ToLower(err.Error()), "privilege") || strings.Contains(strings.ToLower(err.Error()), "administrator") || strings.Contains(strings.ToLower(err.Error()), "root") {
				return 4
			}
			return 1
		}
		fmt.Println(st.Message)
		return 0
	case "uninstall":
		if err := mgr.Uninstall(systemScope); err != nil {
			fmt.Fprintf(os.Stderr, "Service uninstall failed: %v\n", err)
			return 1
		}
		fmt.Println("Service removed. Your data directory was preserved.")
		return 0
	case "start":
		if err := mgr.Start(systemScope); err != nil {
			fmt.Fprintf(os.Stderr, "Service start failed: %v\n", err)
			return 1
		}
		fmt.Println("Service started.")
		return 0
	case "stop":
		if err := mgr.Stop(systemScope); err != nil {
			fmt.Fprintf(os.Stderr, "Service stop failed: %v\n", err)
			return 1
		}
		fmt.Println("Service stopped.")
		return 0
	case "restart":
		if err := mgr.Restart(systemScope); err != nil {
			fmt.Fprintf(os.Stderr, "Service restart failed: %v\n", err)
			return 1
		}
		fmt.Println("Service restarted.")
		return 0
	case "status":
		st, err := mgr.Status(systemScope)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Service status failed: %v\n", err)
			return 1
		}
		fmt.Printf("%s (scope=%s, autoStart=%v)\n", st.Message, st.Scope, st.AutoStart)
		return 0
	default:
		fmt.Fprintf(os.Stderr, "Unknown service action: %s\n", action)
		return 1
	}
}

func readMasked(prompt string) (string, error) {
	fmt.Print(prompt)
	b, err := term.ReadPassword(int(os.Stdin.Fd()))
	fmt.Println()
	if err != nil {
		return "", err
	}
	return string(b), nil
}
