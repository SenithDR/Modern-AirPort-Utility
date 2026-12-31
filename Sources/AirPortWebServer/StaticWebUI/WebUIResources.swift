import Foundation
import AirPortCore

/// Clean, uncluttered, strictly professional, zero-emoji embedded browser UI.
public enum WebUIResources {
    public static let indexHTML = """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>AirPortExpress Web Console</title>
      <style>
        :root { color-scheme: light dark; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; }
        body { margin: 0; background: #f4f5f7; color: #1b1f23; }
        @media (prefers-color-scheme: dark) {
          body { background: #14171a; color: #f0f3f6; }
          .card { background: rgba(34, 39, 46, 0.85) !important; border-color: rgba(255,255,255,0.12) !important; }
        }
        .container { max-width: 960px; margin: 40px auto; padding: 0 20px; }
        .card { background: rgba(255, 255, 255, 0.9); border: 1px solid rgba(0,0,0,0.08); border-radius: 14px; padding: 20px; margin-bottom: 16px; backdrop-filter: blur(18px); }
        h1 { font-size: 24px; margin: 0 0 6px; font-weight: 600; }
        h2 { font-size: 16px; margin: 0 0 10px; font-weight: 600; }
        p { margin: 0 0 12px; color: #57606a; font-size: 14px; }
        input { padding: 9px 12px; border-radius: 8px; border: 1px solid #d0d7de; width: 260px; font-size: 14px; }
        button { padding: 9px 16px; border-radius: 999px; border: none; background: #0969da; color: #fff; font-weight: 500; cursor: pointer; }
        button.secondary { background: #6e7781; }
        .error { color: #cf222e; font-size: 13px; margin-top: 8px; }
        .hidden { display: none; }
      </style>
    </head>
    <body>
      <div class="container">
        <h1>AirPortExpress</h1>
        <p>Password-protected local network console for AirPort Express and AirPlay 2 management.</p>

        <div id="loginCard" class="card">
          <h2>Sign In</h2>
          <p>Enter the Web UI access password to view and manage base stations.</p>
          <input id="passwordInput" type="password" placeholder="Access password" />
          <button onclick="signIn()">Sign In</button>
          <div id="loginError" class="error"></div>
        </div>

        <div id="appArea" class="hidden">
          <div class="card">
            <h2>Discovered AirPort Base Stations</h2>
            <div id="deviceList">Loading...</div>
            <div style="margin-top: 12px;">
              <button class="secondary" onclick="signOut()">Sign Out</button>
            </div>
          </div>
          <div class="card">
            <h2>AirPlay 2 Configuration</h2>
            <p>Authenticate with a base station to inspect or modify speaker name, password, and AirPlay over WAN settings.</p>
          </div>
          <div class="card">
            <h2>Advanced Options and Firmware Maintenance</h2>
            <p>Advanced radio/SNMP/syslog controls and isolated firmware maintenance remain separated from routine settings to prevent accidental changes.</p>
          </div>
        </div>
      </div>

      <script>
        async function signIn() {
          const pw = document.getElementById("passwordInput").value;
          const err = document.getElementById("loginError");
          err.textContent = "";
          const res = await fetch("/api/auth/login", {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ password: pw })
          });
          if (res.ok) {
            document.getElementById("loginCard").classList.add("hidden");
            document.getElementById("appArea").classList.remove("hidden");
            await loadDevices();
          } else {
            const data = await res.json();
            err.textContent = data?.error?.userMessage || "Sign-in failed.";
          }
        }
        async function loadDevices() {
          const res = await fetch("/api/devices");
          if (!res.ok) return;
          const devices = await res.json();
          const el = document.getElementById("deviceList");
          if (!devices.length) {
            el.textContent = "No AirPort base stations discovered yet.";
            return;
          }
          el.innerHTML = devices.map(d => "<div><strong>" + d.name + "</strong> - " + d.modelDisplayName + " (" + d.ipAddress + ")</div>").join("");
        }
        async function signOut() {
          await fetch("/api/auth/logout", { method: "POST" });
          document.getElementById("appArea").classList.add("hidden");
          document.getElementById("loginCard").classList.remove("hidden");
        }
      </script>
    </body>
    </html>
    """
}
