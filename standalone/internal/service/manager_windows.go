//go:build windows

package service

import (
	"fmt"

	"golang.org/x/sys/windows/svc"
	"golang.org/x/sys/windows/svc/mgr"
)

type windowsManager struct{}

// NewManager returns the Windows Service Control Manager adapter.
func NewManager() Manager {
	return &windowsManager{}
}

func (m *windowsManager) Install(exePath, dataDir string, _ bool) (InstallationState, error) {
	scm, err := mgr.Connect()
	if err != nil {
		return InstallationState{}, fmt.Errorf("could not open Windows Service Control Manager (run from an Administrator prompt): %w", err)
	}
	defer scm.Disconnect()

	if existing, err := scm.OpenService(WindowsSvcName); err == nil {
		_ = existing.Close()
		return m.Status(true)
	}

	s, err := scm.CreateService(WindowsSvcName, exePath, mgr.Config{
		DisplayName: "Tarmac Standalone Service",
		Description: "Manages Apple AirPort Express and AirPlay 2 base stations.",
		StartType:   mgr.StartAutomatic,
	}, "run", "--non-interactive", "--data-dir", dataDir)
	if err != nil {
		return InstallationState{}, fmt.Errorf("could not register Windows service: %w", err)
	}
	defer s.Close()
	_ = s.Start()
	return m.Status(true)
}

func (m *windowsManager) Uninstall(_ bool) error {
	scm, err := mgr.Connect()
	if err != nil {
		return fmt.Errorf("could not open Service Control Manager (run as Administrator): %w", err)
	}
	defer scm.Disconnect()

	s, err := scm.OpenService(WindowsSvcName)
	if err != nil {
		return nil
	}
	defer s.Close()
	_, _ = s.Control(svc.Stop)
	return s.Delete()
}

func (m *windowsManager) Start(_ bool) error {
	scm, err := mgr.Connect()
	if err != nil {
		return err
	}
	defer scm.Disconnect()
	s, err := scm.OpenService(WindowsSvcName)
	if err != nil {
		return err
	}
	defer s.Close()
	return s.Start()
}

func (m *windowsManager) Stop(_ bool) error {
	scm, err := mgr.Connect()
	if err != nil {
		return err
	}
	defer scm.Disconnect()
	s, err := scm.OpenService(WindowsSvcName)
	if err != nil {
		return err
	}
	defer s.Close()
	_, err = s.Control(svc.Stop)
	return err
}

func (m *windowsManager) Restart(systemScope bool) error {
	_ = m.Stop(systemScope)
	return m.Start(systemScope)
}

func (m *windowsManager) Status(_ bool) (InstallationState, error) {
	scm, err := mgr.Connect()
	if err != nil {
		return InstallationState{
			Installed:   false,
			Scope:       "none",
			ServiceName: WindowsSvcName,
			Message:     "Run from an Administrator prompt to inspect Windows service state.",
		}, nil
	}
	defer scm.Disconnect()
	s, err := scm.OpenService(WindowsSvcName)
	if err != nil {
		return InstallationState{
			Installed:   false,
			Scope:       "none",
			ServiceName: WindowsSvcName,
			Message:     "Service is not installed.",
		}, nil
	}
	defer s.Close()
	st, err := s.Query()
	running := err == nil && st.State == svc.Running
	msg := "Service is installed and stopped."
	if running {
		msg = "Service is installed and running."
	}
	return InstallationState{
		Installed:   true,
		Scope:       "system",
		ServiceName: WindowsSvcName,
		Running:     running,
		AutoStart:   true,
		Message:     msg,
	}, nil
}
