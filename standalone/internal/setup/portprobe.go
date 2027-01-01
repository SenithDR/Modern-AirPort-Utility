package setup

import (
	"fmt"
	"net"

	"github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config"
)

// ValidatePort verifies that port is within the allowed unprivileged range (1024..65535).
func ValidatePort(port int) (uint16, error) {
	if port < int(config.MinPort) || port > int(config.MaxPort) {
		return 0, fmt.Errorf("please enter a port between %d and %d", config.MinPort, config.MaxPort)
	}
	return uint16(port), nil
}

// IsPortAvailable attempts a brief TCP bind on bindAddress:port to confirm availability.
func IsPortAvailable(bindAddress string, port uint16) bool {
	if bindAddress == "" {
		bindAddress = config.DefaultBindAddress
	}
	ln, err := net.Listen("tcp", fmt.Sprintf("%s:%d", bindAddress, port))
	if err != nil {
		return false
	}
	_ = ln.Close()
	return true
}
