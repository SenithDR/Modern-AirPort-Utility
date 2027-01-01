package airplay

import "strings"

// Configuration models AirPlay 2 settings for an AirPort Express base station.
type Configuration struct {
	IsEnabled        bool   `json:"isEnabled"`
	SpeakerName      string `json:"speakerName"`
	HasPassword      bool   `json:"hasPassword"`
	AllowOverWAN     bool   `json:"allowOverWAN"`
	IsHomeKitManaged bool   `json:"isHomeKitManaged"`
}

// FromProperties maps decoded ACP property display strings into an AirPlay 2 Configuration.
func FromProperties(props map[string]string) Configuration {
	cfg := Configuration{
		IsEnabled:        strings.EqualFold(props["auRR"], "Enabled") || props["auRR"] == "1" || props["auRR"] == "true",
		SpeakerName:      props["auNN"],
		HasPassword:      props["auNP"] != "",
		AllowOverWAN:     strings.EqualFold(props["aWan"], "Enabled") || props["aWan"] == "1" || props["aWan"] == "true",
		IsHomeKitManaged: strings.EqualFold(props["hkSt"], "Enabled") || props["hkSt"] == "1" || props["hkSt"] == "true",
	}
	return cfg
}
