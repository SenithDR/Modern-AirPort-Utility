import Foundation

/// Self-contained, responsive, Liquid Glass PWA web console matching Tarmac macOS app parity.
/// Strictly professional, zero-emoji, zero-external-dependencies.
public enum WebUIResources {
    /// Returns the macOS host app's PNG icon when bundled or available in the workspace.
    public static func appIconPNGData() -> Data? {
        if let bundled = Bundle.main.url(forResource: "AppIcon", withExtension: "png"),
           let data = try? Data(contentsOf: bundled), !data.isEmpty {
            return data
        }
        let repoFallback = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Assets/AppIcon.png")
        if let data = try? Data(contentsOf: repoFallback), !data.isEmpty {
            return data
        }
        return nil
    }

    public static let manifestJSON = """
    {
      "name": "Tarmac",
      "short_name": "Tarmac",
      "description": "Manage Apple AirPort base stations and AirPlay 2 speakers on your local network.",
      "start_url": "/",
      "scope": "/",
      "display": "standalone",
      "orientation": "any",
      "background_color": "#0d1117",
      "theme_color": "#0d1117",
      "icons": [
        {
          "src": "/icon.png",
          "sizes": "512x512",
          "type": "image/png",
          "purpose": "any maskable"
        },
        {
          "src": "/icon.svg",
          "sizes": "any",
          "type": "image/svg+xml"
        }
      ]
    }
    """

    public static let serviceWorkerJS = """
    self.addEventListener("install", () => self.skipWaiting());
    self.addEventListener("activate", (event) => event.waitUntil(self.clients.claim()));
    self.addEventListener("fetch", (event) => {
      if (event.request.url.includes("/api/")) return;
      event.respondWith(fetch(event.request).catch(() => caches.match("/")));
    });
    """

    public static let iconSVG = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
      <defs>
        <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#1c2738"/>
          <stop offset="100%" stop-color="#0b1017"/>
        </linearGradient>
        <linearGradient id="accent" x1="0" y1="0" x2="1" y2="1">
          <stop offset="0%" stop-color="#4da3ff"/>
          <stop offset="100%" stop-color="#226ce0"/>
        </linearGradient>
      </defs>
      <rect width="512" height="512" rx="112" fill="url(#bg)"/>
      <circle cx="256" cy="240" r="144" fill="none" stroke="url(#accent)" stroke-width="22" opacity="0.32"/>
      <circle cx="256" cy="240" r="96" fill="none" stroke="url(#accent)" stroke-width="22" opacity="0.62"/>
      <circle cx="256" cy="240" r="46" fill="none" stroke="url(#accent)" stroke-width="22"/>
      <path d="M256 266 L196 368 H316 Z" fill="url(#accent)"/>
    </svg>
    """

    /// Returns the macOS host app's 180x180 PNG icon for iOS Home Screen / inline PWA embedding.
    public static func appIcon180PNGData() -> Data? {
        if let bundled = Bundle.main.url(forResource: "AppIcon-180", withExtension: "png"),
           let data = try? Data(contentsOf: bundled), !data.isEmpty {
            return data
        }
        return appIconPNGData()
    }

    public static func embeddedAppIconDataURI() -> String {
        if let data = appIcon180PNGData() {
            return "data:image/png;base64,\(data.base64EncodedString())"
        }
        return "/icon.svg"
    }

    public static var indexHTML: String {
        let iconURI = embeddedAppIconDataURI()
        return rawHTML.replacingOccurrences(of: "__TARMAC_ICON_URI__", with: iconURI)
    }

    private static let rawHTML = #"""
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
      <meta name="color-scheme" content="light dark">
      <meta name="theme-color" content="#f1f4f9" media="(prefers-color-scheme: light)">
      <meta name="theme-color" content="#0d1117" media="(prefers-color-scheme: dark)">
      <meta name="apple-mobile-web-app-capable" content="yes">
      <meta name="mobile-web-app-capable" content="yes">
      <meta name="apple-mobile-web-app-status-bar-style" content="black">
      <meta name="apple-mobile-web-app-title" content="Tarmac">
      <link rel="manifest" href="/manifest.webmanifest">
      <link rel="icon" type="image/png" href="__TARMAC_ICON_URI__">
      <link rel="apple-touch-icon" sizes="180x180" href="__TARMAC_ICON_URI__">
      <title>Tarmac</title>
      <style>
        :root {
          color-scheme: light dark;
          --font: -apple-system, BlinkMacSystemFont, "SF Pro Text", "Segoe UI", Roboto, sans-serif;
          --mono: ui-monospace, "SF Mono", SFMono-Regular, Menlo, monospace;

          --bg-light: radial-gradient(circle at 15% 20%, #dce8ff 0%, #f1f4f9 45%, #e8ecf3 100%);
          --bg-dark: radial-gradient(circle at 15% 15%, #162338 0%, #0d1117 48%, #090c10 100%);
          --text-light: #111827;
          --text-dark: #f0f4f8;
          --muted-light: #526071;
          --muted-dark: #94a3b8;
          --surface-light: rgba(255, 255, 255, 0.84);
          --surface-dark: rgba(18, 23, 31, 0.90);
          --surface-solid-light: #ffffff;
          --surface-solid-dark: #161b22;
          --card-light: rgba(255, 255, 255, 0.68);
          --card-dark: rgba(28, 34, 44, 0.66);
          --border-light: rgba(15, 23, 42, 0.12);
          --border-dark: rgba(255, 255, 255, 0.14);
          --accent-light: #0a66ff;
          --accent-dark: #4b9cff;
          --green: #22c55e;
          --orange: #f59e0b;
          --red: #ef4444;
          --shadow: 0 10px 30px rgba(0, 0, 0, 0.22);
          --target-size: 36px;

          --bg: var(--bg-light);
          --text: var(--text-light);
          --muted: var(--muted-light);
          --surface: var(--surface-light);
          --surface-solid: var(--surface-solid-light);
          --card: var(--card-light);
          --border: var(--border-light);
          --accent: var(--accent-light);
        }

        @media (prefers-color-scheme: dark) {
          :root {
            --bg: var(--bg-dark);
            --text: var(--text-dark);
            --muted: var(--muted-dark);
            --surface: var(--surface-dark);
            --surface-solid: var(--surface-solid-dark);
            --card: var(--card-dark);
            --border: var(--border-dark);
            --accent: var(--accent-dark);
          }
        }

        @media (pointer: coarse) {
          :root { --target-size: 42px; }
        }

        * { box-sizing: border-box; }

        html, body {
          margin: 0;
          min-height: 100%;
          font-family: var(--font);
          background: var(--bg);
          background-attachment: fixed;
          color: var(--text);
          overflow-wrap: break-word;
          -webkit-text-size-adjust: 100%;
          scroll-padding-bottom: calc(6rem + env(safe-area-inset-bottom, 0px));
        }

        h1, h2, h3 { text-wrap: balance; margin: 0; }
        p { text-wrap: pretty; margin: 0; }
        a, code { overflow-wrap: anywhere; }

        .hidden { display: none !important; }

        /* Login Screen */
        .login-wrap {
          min-height: 100dvh;
          display: grid;
          place-items: center;
          padding: max(20px, env(safe-area-inset-top, 0px)) max(16px, env(safe-area-inset-right, 0px)) max(20px, env(safe-area-inset-bottom, 0px)) max(16px, env(safe-area-inset-left, 0px));
        }

        .glass-panel {
          background: var(--surface);
          border: 1px solid var(--border);
          backdrop-filter: blur(26px) saturate(160%);
          -webkit-backdrop-filter: blur(26px) saturate(160%);
          border-radius: 18px;
          box-shadow: var(--shadow);
        }

        .login-card {
          width: min(420px, 100%);
          padding: 28px;
          display: flex;
          flex-direction: column;
          gap: 14px;
        }

        .brand-row {
          display: flex;
          align-items: center;
          gap: 12px;
        }
        .brand-row img {
          width: 48px;
          height: 48px;
          border-radius: 12px;
          object-fit: cover;
        }

        /* App Shell */
        .app-shell {
          display: grid;
          grid-template-columns: 280px minmax(0, 1fr);
          min-height: 100dvh;
          overflow-x: clip;
        }

        .sidebar {
          position: sticky;
          top: 0;
          height: 100dvh;
          display: flex;
          flex-direction: column;
          background: var(--surface-solid);
          border-right: 1px solid var(--border);
          padding-top: calc(env(safe-area-inset-top, 0px) + 6px);
          padding-left: env(safe-area-inset-left, 0px);
          overflow: hidden;
          z-index: 40;
        }

        .sidebar-header {
          display: flex;
          align-items: center;
          justify-content: space-between;
          padding: 12px 14px;
          border-bottom: 1px solid var(--border);
        }

        .sidebar-title {
          display: flex;
          align-items: center;
          gap: 10px;
          font-size: 16px;
          font-weight: 600;
        }
        .sidebar-title img {
          width: 28px;
          height: 28px;
          border-radius: 7px;
          object-fit: cover;
        }

        .sidebar-list {
          flex: 1;
          overflow-y: auto;
          padding: 12px 10px;
          display: flex;
          flex-direction: column;
          gap: 8px;
        }

        .sidebar-label {
          font-size: 11px;
          font-weight: 600;
          letter-spacing: 0.04em;
          text-transform: uppercase;
          color: var(--muted);
          padding: 0 6px;
        }

        .device-card {
          width: 100%;
          text-align: left;
          padding: 12px;
          border-radius: 14px;
          border: 1px solid var(--border);
          background: var(--card);
          color: var(--text);
          cursor: pointer;
          display: flex;
          flex-direction: column;
          gap: 3px;
          min-block-size: var(--target-size);
          transition: background 140ms ease, border-color 140ms ease;
        }
        .device-card:hover { background: rgba(127, 127, 127, 0.14); }
        .device-card.active {
          border-color: var(--accent);
          background: color-mix(in srgb, var(--accent) 18%, transparent);
        }

        .device-card-name { font-size: 14px; font-weight: 600; }
        .device-card-sub { font-size: 12px; color: var(--muted); }
        .status-row {
          display: flex;
          align-items: center;
          gap: 6px;
          font-size: 11px;
          color: var(--muted);
          margin-top: 2px;
        }
        .dot {
          width: 7px;
          height: 7px;
          border-radius: 50%;
          display: inline-block;
          background: var(--muted);
        }
        .dot.online { background: var(--green); }
        .dot.warning { background: var(--orange); }
        .dot.offline { background: var(--muted); }
        .connected-tag { color: var(--accent); font-weight: 600; }

        .sidebar-footer {
          padding: 10px 12px max(12px, env(safe-area-inset-bottom, 0px));
          border-top: 1px solid var(--border);
          display: flex;
          align-items: center;
          gap: 8px;
          width: 100%;
          min-width: 0;
        }
        .sidebar-footer .btn-icon {
          padding: 0;
          width: var(--target-size);
          height: var(--target-size);
          min-inline-size: var(--target-size);
          flex-shrink: 0;
          border-radius: 50%;
        }

        /* Main Area */
        .main-pane {
          display: flex;
          flex-direction: column;
          min-width: 0;
          width: 100%;
          min-height: 100dvh;
          overflow-x: clip;
        }

        .topbar {
          position: sticky;
          top: 0;
          z-index: 20;
          display: flex;
          flex-direction: column;
          gap: 10px;
          padding: calc(env(safe-area-inset-top, 0px) + 12px) max(16px, env(safe-area-inset-right, 0px)) 12px max(16px, env(safe-area-inset-left, 0px));
          background: var(--surface-solid);
          border-bottom: 1px solid var(--border);
        }

        .topbar-row {
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 10px;
          width: 100%;
        }

        .topbar-title {
          font-size: 15px;
          font-weight: 600;
          color: var(--text);
          white-space: nowrap;
          overflow: hidden;
          text-overflow: ellipsis;
        }

        .tab-bar {
          display: flex;
          align-items: center;
          gap: 4px;
          padding: 4px;
          border-radius: 999px;
          border: 1px solid var(--border);
          background: var(--card);
          overflow-x: auto;
          -webkit-overflow-scrolling: touch;
          scrollbar-width: none;
          width: 100%;
        }
        .tab-bar::-webkit-scrollbar { display: none; }

        .tab-btn {
          border: none;
          background: transparent;
          color: var(--muted);
          font-family: inherit;
          font-size: 13px;
          font-weight: 500;
          padding: 0 14px;
          min-block-size: calc(var(--target-size) - 4px);
          border-radius: 999px;
          cursor: pointer;
          white-space: nowrap;
          flex: 0 0 auto;
          transition: background 140ms ease, color 140ms ease;
        }
        .tab-btn:hover { background: rgba(127, 127, 127, 0.14); color: var(--text); }
        .tab-btn.active { background: color-mix(in srgb, var(--accent) 24%, transparent); color: var(--text); font-weight: 600; }

        .content-scroll {
          flex: 1;
          padding: 18px max(16px, env(safe-area-inset-right, 0px)) calc(116px + env(safe-area-inset-bottom, 0px)) max(16px, env(safe-area-inset-left, 0px));
          max-width: 940px;
          width: 100%;
          margin: 0 auto;
        }

        .section-head { margin-bottom: 16px; }
        .section-head h2 { font-size: 22px; font-weight: 600; margin-bottom: 4px; }
        .section-head p { font-size: 14px; color: var(--muted); }

        .group-card {
          background: var(--card);
          border: 1px solid var(--border);
          border-radius: 14px;
          padding: 16px;
          margin-bottom: 14px;
          backdrop-filter: blur(18px);
          -webkit-backdrop-filter: blur(18px);
        }
        .group-title {
          font-size: 12px;
          font-weight: 600;
          letter-spacing: 0.03em;
          color: var(--muted);
          margin-bottom: 12px;
          text-transform: uppercase;
        }

        .field {
          display: flex;
          flex-direction: column;
          gap: 6px;
          margin-bottom: 12px;
        }
        .field:last-child { margin-bottom: 0; }
        .field label { font-size: 13px; font-weight: 500; }
        .field-hint { font-size: 12px; color: var(--muted); }

        /* 16px minimum prevents iOS Safari / PWA auto-zoom when focusing inputs */
        input[type="text"], input[type="password"], input[type="number"], select, textarea {
          width: 100%;
          min-block-size: var(--target-size);
          padding: 9px 12px;
          border-radius: 10px;
          border: 1px solid var(--border);
          background: var(--surface-solid);
          color: var(--text);
          font-family: inherit;
          font-size: 16px;
        }

        .toggle-row {
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 12px;
          min-block-size: var(--target-size);
          padding: 4px 0;
          font-size: 14px;
          cursor: pointer;
        }
        .toggle-row input[type="checkbox"] {
          width: 20px;
          height: 20px;
          accent-color: var(--accent);
          flex-shrink: 0;
        }

        .kv-row {
          display: flex;
          justify-content: space-between;
          align-items: center;
          gap: 12px;
          padding: 9px 0;
          border-bottom: 1px solid var(--border);
          font-size: 14px;
        }
        .kv-row:last-child { border-bottom: none; }
        .kv-key { color: var(--muted); }
        .kv-val { font-weight: 500; text-align: right; font-family: var(--mono); font-size: 13px; word-break: break-word; }

        /* Buttons (Liquid Glass Capsules) */
        .btn {
          display: inline-flex;
          align-items: center;
          justify-content: center;
          gap: 6px;
          min-block-size: var(--target-size);
          padding: 0 16px;
          border-radius: 999px;
          border: 1px solid var(--border);
          background: var(--card);
          color: var(--text);
          font-family: inherit;
          font-size: 13px;
          font-weight: 500;
          cursor: pointer;
          white-space: nowrap;
          backdrop-filter: blur(18px);
          -webkit-backdrop-filter: blur(18px);
          transition: background 140ms ease;
        }
        .btn:hover:not(:disabled) { background: rgba(127, 127, 127, 0.16); }
        .btn:disabled { opacity: 0.45; cursor: not-allowed; }
        .btn.primary {
          background: color-mix(in srgb, var(--accent) 22%, var(--card));
          border-color: color-mix(in srgb, var(--accent) 55%, transparent);
        }
        .btn.danger { color: var(--red); border-color: color-mix(in srgb, var(--red) 45%, transparent); }

        /* Fixed Bottom Footer Bar */
        .footer-bar {
          position: fixed;
          bottom: 0;
          right: 0;
          left: 280px;
          z-index: 20;
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 8px;
          padding: 10px max(16px, env(safe-area-inset-right, 0px)) max(12px, env(safe-area-inset-bottom, 0px)) max(16px, env(safe-area-inset-left, 0px));
          background: var(--surface-solid);
          border-top: 1px solid var(--border);
        }
        .footer-group {
          display: flex;
          gap: 8px;
          flex-wrap: wrap;
        }

        /* Toast Banner (centered over content pane) */
        .toast-layer {
          position: fixed;
          top: calc(env(safe-area-inset-top, 0px) + 114px);
          left: 280px;
          right: 0;
          margin: 0 auto;
          width: auto;
          max-width: 560px;
          padding: 0 18px;
          z-index: 60;
          display: flex;
          flex-direction: column;
          gap: 8px;
          pointer-events: none;
        }
        .toast {
          pointer-events: auto;
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 12px;
          padding: 11px 14px;
          border-radius: 12px;
          background: var(--surface-solid);
          border: 1.5px solid var(--accent);
          box-shadow: 0 12px 30px rgba(0, 0, 0, 0.35);
          font-size: 13px;
          font-weight: 500;
        }
        .toast.success { border-color: var(--green); }
        .toast.error { border-color: var(--orange); }

        /* Banner */
        .callout {
          padding: 12px 14px;
          border-radius: 12px;
          border: 1px solid var(--border);
          margin-bottom: 14px;
          font-size: 13px;
        }
        .callout.warn { border-color: color-mix(in srgb, var(--orange) 55%, transparent); background: color-mix(in srgb, var(--orange) 12%, transparent); }
        .callout.danger { border-color: color-mix(in srgb, var(--red) 55%, transparent); background: color-mix(in srgb, var(--red) 12%, transparent); }
        .callout.info { border-color: color-mix(in srgb, var(--accent) 45%, transparent); background: color-mix(in srgb, var(--accent) 12%, transparent); }

        /* Raw Inspector */
        .raw-toggle {
          width: 100%;
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 10px;
          background: transparent;
          border: none;
          color: var(--text);
          font-family: inherit;
          font-size: 14px;
          font-weight: 600;
          padding: 6px 0;
          min-block-size: var(--target-size);
          cursor: pointer;
          text-align: left;
        }
        .raw-item {
          width: 100%;
          text-align: left;
          background: transparent;
          border: none;
          border-top: 1px solid var(--border);
          color: inherit;
          padding: 10px 4px;
          font-size: 12px;
          cursor: pointer;
          display: block;
        }
        .raw-item:hover { background: rgba(127, 127, 127, 0.08); }
        .raw-item-top {
          display: flex;
          justify-content: space-between;
          gap: 8px;
          flex-wrap: wrap;
        }
        .raw-key { font-family: var(--mono); font-weight: 600; }
        .raw-val { font-family: var(--mono); color: var(--text); word-break: break-all; }
        .raw-desc { color: var(--muted); margin-top: 3px; line-height: 1.35; }
        .raw-edit-bar {
          display: grid;
          grid-template-columns: 96px minmax(0, 1fr) auto;
          gap: 8px;
          margin-top: 12px;
          padding-top: 12px;
          border-top: 1px solid var(--border);
        }

        /* Firmware Catalog Rows */
        .fw-row {
          width: 100%;
          display: flex;
          align-items: center;
          justify-content: space-between;
          gap: 10px;
          padding: 12px;
          margin-top: 8px;
          border-radius: 12px;
          border: 1px solid var(--border);
          background: var(--surface-solid);
          color: var(--text);
          font-family: inherit;
          text-align: left;
          cursor: pointer;
        }
        .fw-row:hover { border-color: var(--accent); }
        .fw-row.selected { border-color: var(--accent); background: color-mix(in srgb, var(--accent) 12%, var(--surface-solid)); }
        .fw-row-meta { display: flex; flex-direction: column; gap: 4px; }
        .fw-badges { display: flex; gap: 6px; flex-wrap: wrap; align-items: center; }

        /* Network Layout Topology */
        .topo-wrap {
          display: flex;
          flex-direction: column;
          align-items: center;
          padding: 16px;
        }
        .topo-node {
          width: min(240px, 100%);
          padding: 14px;
          border-radius: 16px;
          border: 1px solid var(--border);
          background: var(--surface-solid);
          color: var(--text);
          text-align: center;
          cursor: pointer;
        }
        .topo-node:hover { border-color: var(--accent); }
        .topo-grid {
          display: flex;
          flex-wrap: wrap;
          justify-content: center;
          gap: 20px;
          margin-top: 16px;
          width: 100%;
        }
        .topo-link {
          display: flex;
          flex-direction: column;
          align-items: center;
          gap: 4px;
          margin-bottom: 6px;
        }
        .topo-line {
          width: 2px;
          height: 30px;
          background: var(--green);
        }
        .topo-line.wireless {
          background: repeating-linear-gradient(to bottom, var(--accent) 0 5px, transparent 5px 9px);
        }
        .badge {
          display: inline-block;
          font-size: 11px;
          font-weight: 600;
          padding: 2px 8px;
          border-radius: 999px;
          background: color-mix(in srgb, var(--accent) 18%, transparent);
          color: var(--text);
        }
        .badge.green { background: color-mix(in srgb, var(--green) 22%, transparent); }
        .badge.orange { background: color-mix(in srgb, var(--orange) 24%, transparent); }

        .verify-ok { color: var(--green); font-weight: 600; font-size: 13px; }
        .verify-fail { color: var(--red); font-weight: 600; font-size: 13px; }

        /* Native Dialog Modals */
        dialog {
          width: min(500px, calc(100% - 24px));
          border: 1px solid var(--border);
          border-radius: 18px;
          padding: 22px;
          background: var(--surface-solid);
          color: var(--text);
          box-shadow: 0 24px 60px rgba(0, 0, 0, 0.45);
        }
        dialog:modal { overscroll-behavior: contain; }
        dialog::backdrop {
          background: rgba(0, 0, 0, 0.55);
          backdrop-filter: blur(6px);
          overflow: hidden;
          overscroll-behavior: contain;
        }
        dialog h1 { font-size: 18px; font-weight: 600; margin-bottom: 8px; }
        .diff-row {
          padding: 8px 0;
          border-bottom: 1px solid var(--border);
          font-size: 13px;
        }
        .diff-row:last-child { border-bottom: none; }
        .dialog-actions {
          display: flex;
          justify-content: flex-end;
          gap: 8px;
          margin-top: 16px;
        }

        /* Mobile Drawer & Responsive Footer */
        .mobile-menu-btn { display: none; }
        .drawer-backdrop { display: none; }

        @media (max-width: 820px) {
          .app-shell { grid-template-columns: 1fr; }
          .sidebar {
            position: fixed;
            left: 0;
            top: 0;
            bottom: 0;
            width: min(300px, 84vw);
            transform: translateX(-105%);
            transition: transform 200ms ease;
          }
          .sidebar.open { transform: translateX(0); }
          .drawer-backdrop.open {
            display: block;
            position: fixed;
            inset: 0;
            background: rgba(0, 0, 0, 0.55);
            z-index: 35;
          }
          .mobile-menu-btn { display: inline-flex; }
          .footer-bar { left: 0; }
          .toast-layer { left: 0; right: 0; padding: 0 14px; }
          .footer-summary-wrap {
            display: grid !important;
            grid-template-columns: 1fr 1fr;
            width: 100%;
            gap: 8px;
          }
          .footer-summary-wrap .footer-group {
            display: contents;
          }
          .footer-summary-wrap .btn { width: 100%; padding: 0 10px; font-size: 12px; }
          .raw-edit-bar { grid-template-columns: 80px minmax(0, 1fr); }
          .raw-edit-bar button { grid-column: 1 / -1; width: 100%; }
        }
      </style>
    </head>
    <body>
      <div id="toastLayer" class="toast-layer" aria-live="polite"></div>

      <!-- Login View -->
      <section id="loginView" class="login-wrap">
        <div class="glass-panel login-card">
          <div class="brand-row">
            <img src="__TARMAC_ICON_URI__" alt="Tarmac app icon">
            <div>
              <h1>Tarmac</h1>
              <p class="field-hint">AirPort Express and AirPlay 2 Web Console</p>
            </div>
          </div>
          <p class="field-hint">Enter the Web UI access password configured in Tarmac Settings.</p>
          <form id="loginForm">
            <div class="field">
              <label for="webPassword">Access Password</label>
              <input id="webPassword" type="password" autocomplete="current-password" placeholder="Enter password" required>
            </div>
            <div id="loginError" class="callout danger hidden"></div>
            <button type="submit" class="btn primary" style="width:100%;">Sign In</button>
          </form>
        </div>
      </section>

      <!-- Authenticated App Shell -->
      <div id="appShell" class="app-shell hidden">
        <div id="drawerBackdrop" class="drawer-backdrop" onclick="toggleDrawer(false)"></div>

        <aside id="sidebar" class="sidebar" aria-label="AirPort Base Stations">
          <div class="sidebar-header">
            <div class="sidebar-title">
              <img src="__TARMAC_ICON_URI__" alt="" aria-hidden="true">
              <span>Tarmac</span>
            </div>
            <button type="button" class="btn mobile-menu-btn" aria-label="Close sidebar" onclick="toggleDrawer(false)">Close</button>
          </div>
          <div class="sidebar-list">
            <div class="sidebar-label">AirPort Base Stations</div>
            <div id="sidebarDevices"></div>
          </div>
          <div class="sidebar-footer">
            <button type="button" class="btn" style="flex:1;min-inline-size:0;padding:0 12px;" onclick="openConnectDialog()">Configure Other</button>
            <button type="button" class="btn btn-icon" aria-label="Network Layout" title="Network Layout" onclick="selectTab('layout')">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><circle cx="12" cy="5" r="3"/><circle cx="5" cy="19" r="3"/><circle cx="19" cy="19" r="3"/><path d="M12 8v4m0 0l-5.5 4.5M12 12l5.5 4.5"/></svg>
            </button>
            <button type="button" class="btn btn-icon" aria-label="Refresh Devices" title="Refresh" onclick="loadDevices(true)">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 12a9 9 0 1 1-2.64-6.36"/><polyline points="21 3 21 9 15 9"/></svg>
            </button>
          </div>
        </aside>

        <main class="main-pane">
          <header class="topbar">
            <div class="topbar-row">
              <button type="button" class="btn mobile-menu-btn" onclick="toggleDrawer(true)">Devices</button>
              <div id="topbarTitle" class="topbar-title">Tarmac</div>
              <button type="button" class="btn" onclick="signOut()">Sign Out</button>
            </div>
            <nav id="tabBar" class="tab-bar" aria-label="Device Sections"></nav>
          </header>

          <div id="contentArea" class="content-scroll"></div>
          <footer id="footerBar" class="footer-bar hidden"></footer>
        </main>
      </div>

      <!-- Device Sign-In / Configure Other Dialog -->
      <dialog id="connectDialog" aria-labelledby="connectDialogTitle">
        <h1 id="connectDialogTitle">Connect to Base Station</h1>
        <p class="field-hint" style="margin-bottom:14px;">Enter the base station IP address or hostname and administrator password.</p>
        <form id="connectForm">
          <div class="field">
            <label for="connectHost">IP Address or Hostname</label>
            <input id="connectHost" type="text" placeholder="10.0.1.1" required>
          </div>
          <div class="field">
            <label for="connectPassword">Base Station Password</label>
            <input id="connectPassword" type="password" placeholder="Administrator password" required>
          </div>
          <div id="connectError" class="callout danger hidden"></div>
          <div class="dialog-actions">
            <button type="button" class="btn" onclick="document.getElementById('connectDialog').close()">Cancel</button>
            <button type="submit" id="connectSubmitBtn" class="btn primary">Connect</button>
          </div>
        </form>
      </dialog>

      <!-- Review & Confirm Changes Dialog -->
      <dialog id="reviewDialog" aria-labelledby="reviewDialogTitle">
        <h1 id="reviewDialogTitle">Review Changes</h1>
        <div id="reviewWarnings"></div>
        <div id="reviewDiffs"></div>
        <div class="dialog-actions">
          <button type="button" class="btn" autofocus onclick="document.getElementById('reviewDialog').close()">Cancel</button>
          <button type="button" id="confirmApplyBtn" class="btn primary" onclick="confirmApply()">Apply Changes</button>
        </div>
      </dialog>

      <!-- Destructive Confirmation Dialog -->
      <dialog id="confirmDialog" aria-labelledby="confirmDialogTitle">
        <h1 id="confirmDialogTitle">Confirm Action</h1>
        <p id="confirmDialogMessage" class="field-hint"></p>
        <div class="dialog-actions">
          <button type="button" class="btn" autofocus onclick="document.getElementById('confirmDialog').close()">Cancel</button>
          <button type="button" id="confirmDialogActionBtn" class="btn danger">Confirm</button>
        </div>
      </dialog>

      <script>
        if ("serviceWorker" in navigator) {
          navigator.serviceWorker.register("/sw.js").catch(() => {});
        }

        const TABS = [
          { id: "summary", label: "Summary" },
          { id: "airPlay", label: "AirPlay" },
          { id: "baseStation", label: "Base Station" },
          { id: "internet", label: "Internet" },
          { id: "wireless", label: "Wireless" },
          { id: "network", label: "Network" },
          { id: "advanced", label: "Advanced" },
          { id: "firmware", label: "Firmware" },
          { id: "layout", label: "Layout" }
        ];

        const state = {
          devices: [],
          selectedDeviceId: null,
          activeTab: "summary",
          deviceState: null,
          topology: null,
          firmwareCatalog: [],
          selectedFirmwareVersion: null,
          firmwareVerification: null,
          isVerifyingFirmware: false,
          firmwareRiskAcknowledged: false,
          showRawInspector: false,
          rawEditKey: "",
          rawEditValue: "",
          pendingChangeSet: null
        };

        function esc(value) {
          return String(value ?? "")
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
            .replace(/"/g, "&quot;")
            .replace(/'/g, "&#39;");
        }

        function toast(message, kind = "info") {
          const layer = document.getElementById("toastLayer");
          const el = document.createElement("div");
          el.className = "toast " + kind;
          const span = document.createElement("span");
          span.textContent = message;
          const closeBtn = document.createElement("button");
          closeBtn.type = "button";
          closeBtn.className = "btn";
          closeBtn.style.minBlockSize = "30px";
          closeBtn.style.padding = "0 10px";
          closeBtn.textContent = "Dismiss";
          closeBtn.onclick = () => el.remove();
          el.appendChild(span);
          el.appendChild(closeBtn);
          layer.appendChild(el);
          setTimeout(() => el.remove(), 6000);
        }

        function toggleDrawer(open) {
          document.getElementById("sidebar").classList.toggle("open", open);
          document.getElementById("drawerBackdrop").classList.toggle("open", open);
        }

        async function api(path, options = {}) {
          const res = await fetch(path, {
            credentials: "same-origin",
            headers: { "Content-Type": "application/json", ...(options.headers || {}) },
            ...options
          });
          if (res.status === 401 && path !== "/api/auth/login") {
            showLogin();
            throw new Error("Please sign in to continue.");
          }
          const ct = res.headers.get("content-type") || "";
          const data = ct.includes("application/json") ? await res.json() : await res.text();
          if (!res.ok) {
            const msg = data?.error?.userMessage || "Request failed.";
            const step = data?.error?.nextStep ? " " + data.error.nextStep : "";
            throw new Error(msg + step);
          }
          return data;
        }

        function showLogin() {
          document.getElementById("appShell").classList.add("hidden");
          document.getElementById("loginView").classList.remove("hidden");
        }

        function showApp() {
          document.getElementById("loginView").classList.add("hidden");
          document.getElementById("appShell").classList.remove("hidden");
        }

        document.getElementById("loginForm").addEventListener("submit", async (e) => {
          e.preventDefault();
          const err = document.getElementById("loginError");
          err.classList.add("hidden");
          try {
            await api("/api/auth/login", {
              method: "POST",
              body: JSON.stringify({ password: document.getElementById("webPassword").value })
            });
            document.getElementById("webPassword").value = "";
            showApp();
            await loadDevices();
          } catch (ex) {
            err.textContent = ex.message;
            err.classList.remove("hidden");
          }
        });

        async function signOut() {
          try { await api("/api/auth/logout", { method: "POST" }); } catch {}
          showLogin();
        }

        async function loadDevices(notify = false) {
          try {
            const devices = await api("/api/devices");
            state.devices = devices;
            renderSidebar();
            renderTabs();
            if (!state.selectedDeviceId && devices.length > 0) {
              state.selectedDeviceId = devices[0].id;
            }
            if (state.activeTab === "layout") {
              await loadTopology();
            } else if (state.selectedDeviceId) {
              await loadDeviceState(state.selectedDeviceId);
            } else {
              renderContent();
            }
            if (notify) toast("Device list refreshed.", "info");
          } catch (ex) {
            toast(ex.message, "error");
          }
        }

        async function loadDeviceState(id) {
          try {
            state.deviceState = await api("/api/devices/" + encodeURIComponent(id) + "/state");
            document.getElementById("topbarTitle").textContent = state.deviceState?.station?.name || "Tarmac";
            renderSidebar();
            renderContent();
          } catch (ex) {
            toast(ex.message, "error");
          }
        }

        async function loadTopology() {
          try {
            state.topology = await api("/api/topology");
            document.getElementById("topbarTitle").textContent = "Network Layout";
            renderContent();
          } catch (ex) {
            toast(ex.message, "error");
          }
        }

        async function selectDevice(id) {
          state.selectedDeviceId = id;
          if (state.activeTab === "layout") state.activeTab = "summary";
          toggleDrawer(false);
          renderTabs();
          await loadDeviceState(id);
        }

        async function selectTab(tabId) {
          state.activeTab = tabId;
          toggleDrawer(false);
          renderTabs();
          if (tabId === "layout") {
            await loadTopology();
          } else {
            document.getElementById("topbarTitle").textContent = state.deviceState?.station?.name || "Tarmac";
            renderContent();
          }
        }

        function renderSidebar() {
          const el = document.getElementById("sidebarDevices");
          if (!state.devices.length) {
            el.innerHTML = `<div class="group-card" style="font-size:13px;color:var(--muted);">No devices discovered yet. Use Configure Other to connect by IP address.</div>`;
            return;
          }
          el.innerHTML = state.devices.map(d => {
            const active = d.id === state.selectedDeviceId ? " active" : "";
            const isAuthed = state.deviceState && state.deviceState.station?.id === d.id && state.deviceState.isAuthenticated;
            const dotClass = d.healthStatus === "warning" ? "warning" : (d.healthStatus === "offline" ? "offline" : "online");
            return `
              <button type="button" class="device-card${active}" onclick="selectDevice('${esc(d.id)}')">
                <span class="device-card-name">${esc(d.name)}</span>
                <span class="device-card-sub">${esc(d.airPlaySpeakerName || d.modelDisplayName)}</span>
                <span class="status-row">
                  <span class="dot ${dotClass}"></span>
                  <span>${esc(d.healthStatus === "healthy" ? "Online" : d.healthStatus)}</span>
                  ${isAuthed ? `<span class="connected-tag">Connected</span>` : ""}
                </span>
              </button>
            `;
          }).join("");
        }

        function renderTabs() {
          const bar = document.getElementById("tabBar");
          bar.innerHTML = TABS.map(t =>
            `<button type="button" class="tab-btn${state.activeTab === t.id ? " active" : ""}" onclick="selectTab('${t.id}')">${esc(t.label)}</button>`
          ).join("");
        }

        function openConnectDialog(host = "") {
          const dlg = document.getElementById("connectDialog");
          document.getElementById("connectHost").value = host;
          document.getElementById("connectPassword").value = "";
          document.getElementById("connectError").classList.add("hidden");
          dlg.showModal();
        }

        document.getElementById("connectForm").addEventListener("submit", async (e) => {
          e.preventDefault();
          const btn = document.getElementById("connectSubmitBtn");
          const err = document.getElementById("connectError");
          err.classList.add("hidden");
          btn.disabled = true;
          btn.textContent = "Connecting...";
          try {
            const host = document.getElementById("connectHost").value.trim();
            const password = document.getElementById("connectPassword").value;
            const ds = await api("/api/devices/connect", {
              method: "POST",
              body: JSON.stringify({ host, password, deviceId: state.selectedDeviceId })
            });
            state.selectedDeviceId = ds.station.id;
            state.deviceState = ds;
            document.getElementById("connectDialog").close();
            toast("Connected to " + ds.station.name + ".", "success");
            await loadDevices();
          } catch (ex) {
            err.textContent = ex.message;
            err.classList.remove("hidden");
          } finally {
            btn.disabled = false;
            btn.textContent = "Connect";
          }
        });

        function renderContent() {
          const area = document.getElementById("contentArea");
          const footer = document.getElementById("footerBar");
          footer.classList.add("hidden");
          footer.innerHTML = "";

          if (state.activeTab === "layout") {
            renderLayout(area);
            return;
          }

          if (!state.deviceState || !state.deviceState.station) {
            area.innerHTML = `
              <div class="group-card" style="text-align:center;padding:36px 20px;">
                <h2>Select an AirPort Base Station</h2>
                <p class="field-hint" style="margin:8px 0 16px;">Choose a discovered device from the sidebar, or connect directly by IP address.</p>
                <button type="button" class="btn primary" onclick="openConnectDialog()">Configure Other</button>
              </div>`;
            return;
          }

          const ds = state.deviceState;
          const s = ds.station;
          const authed = ds.isAuthenticated;

          if (!authed && state.activeTab !== "summary" && state.activeTab !== "firmware") {
            area.innerHTML = `
              <div class="callout info" style="display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap;">
                <span>Sign in with the base station password to view and edit ${esc(s.name)} settings.</span>
                <button type="button" class="btn primary" onclick="openConnectDialog('${esc(s.ipAddress)}')">Sign In to Device</button>
              </div>`;
            return;
          }

          switch (state.activeTab) {
            case "summary": renderSummary(area, footer, ds); break;
            case "airPlay": renderAirPlay(area, footer, ds); break;
            case "baseStation": renderBaseStation(area, footer, ds); break;
            case "internet": renderInternet(area, footer, ds); break;
            case "wireless": renderWireless(area, footer, ds); break;
            case "network": renderNetwork(area, footer, ds); break;
            case "advanced": renderAdvanced(area, footer, ds); break;
            case "firmware": renderFirmware(area, footer, ds); break;
          }
        }

        function renderSummary(area, footer, ds) {
          const s = ds.station;
          area.innerHTML = `
            <div class="section-head">
              <h2>${esc(s.name)}</h2>
              <p>${esc(s.modelDisplayName)}</p>
            </div>
            ${!ds.isAuthenticated ? `
              <div class="callout info" style="display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap;">
                <span>Sign in to read current AirPlay and router settings or make changes.</span>
                <button type="button" class="btn primary" onclick="openConnectDialog('${esc(s.ipAddress)}')">Sign In</button>
              </div>` : ""}
            <div class="group-card">
              <div class="group-title">Device Information</div>
              <div class="kv-row"><span class="kv-key">Status</span><span class="kv-val">${esc(s.healthStatus === "healthy" ? "Online" : s.healthStatus)}</span></div>
              <div class="kv-row"><span class="kv-key">IP / Host</span><span class="kv-val">${esc(s.ipAddress)}</span></div>
              <div class="kv-row"><span class="kv-key">Firmware</span><span class="kv-val">${esc(s.firmwareVersion)}</span></div>
              <div class="kv-row"><span class="kv-key">AirPlay Speaker</span><span class="kv-val">${esc(ds.airPlay?.speakerName || s.airPlaySpeakerName || "Not set")}</span></div>
              <div class="kv-row"><span class="kv-key">Connection</span><span class="kv-val">${esc(s.connectionPath)}</span></div>
              <div class="kv-row"><span class="kv-key">MAC Address</span><span class="kv-val">${esc(s.macAddress || "Unknown")}</span></div>
            </div>`;
          footer.classList.remove("hidden");
          footer.innerHTML = `
            <div class="footer-summary-wrap" style="display:flex;align-items:center;justify-content:space-between;width:100%;gap:10px;">
              <div class="footer-group">
                <button type="button" class="btn" ${!ds.isAuthenticated ? "disabled" : ""} onclick="exportBackup('baseconfig')">Export .baseconfig</button>
                <button type="button" class="btn" ${!ds.isAuthenticated ? "disabled" : ""} onclick="exportBackup('apxconfig')">Export .apxconfig</button>
              </div>
              <div class="footer-group">
                <button type="button" class="btn" ${!ds.isAuthenticated ? "disabled" : ""} onclick="askMaintenance('restart')">Restart Base Station</button>
                <button type="button" class="btn danger" ${!ds.isAuthenticated ? "disabled" : ""} onclick="askMaintenance('restore-defaults')">Restore Defaults</button>
              </div>
            </div>`;
        }

        function renderAirPlay(area, footer, ds) {
          const ap = ds.airPlay;
          area.innerHTML = `
            <div class="section-head">
              <h2>AirPlay and AirPlay 2</h2>
              <p>Manage how this AirPort Express appears as an audio speaker on your network.</p>
            </div>
            ${ap.isHomeKitManaged ? `<div class="callout info">This AirPort Express is managed by Apple Home. Use the Home app to change access restrictions safely.</div>` : ""}
            <div class="group-card">
              <div class="group-title">Speaker Configuration</div>
              <label class="toggle-row"><span>Enable AirPlay</span><input id="apEnabled" type="checkbox" ${ap.isEnabled ? "checked" : ""}></label>
              <div class="field"><label for="apName">AirPlay Speaker Name</label><input id="apName" type="text" value="${esc(ap.speakerName)}"></div>
              <label class="toggle-row"><span>Enable AirPlay over WAN</span><input id="apWAN" type="checkbox" ${ap.allowOverWAN ? "checked" : ""}></label>
            </div>
            <div class="group-card">
              <div class="group-title">Speaker Password</div>
              <p class="field-hint" style="margin-bottom:10px;">${ap.hasPassword ? "A speaker password is currently set." : "No speaker password is set."}</p>
              ${ap.hasPassword ? `<label class="toggle-row"><span>Remove existing speaker password</span><input id="apClearPw" type="checkbox"></label>` : ""}
              <div class="field"><label for="apNewPw">New Speaker Password (optional)</label><input id="apNewPw" type="password" placeholder="Leave blank to keep current"></div>
            </div>`;
          footer.classList.remove("hidden");
          footer.innerHTML = `<span></span><button type="button" class="btn primary" onclick="stageAirPlay()">Review Changes</button>`;
        }

        function renderBaseStation(area, footer, ds) {
          const b = ds.core.baseStation;
          const tzList = (Intl.supportedValuesOf ? Intl.supportedValuesOf("timeZone") : [Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC"]);
          const selectedTZ = b.timeZoneIdentifier || Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
          if (!tzList.includes(selectedTZ)) tzList.unshift(selectedTZ);
          area.innerHTML = `
            <div class="section-head">
              <h2>Base Station</h2>
              <p>Set the device name, administrator password, and system preferences.</p>
            </div>
            <div class="group-card">
              <div class="group-title">Identity and Access</div>
              <div class="field"><label for="bsName">Base Station Name</label><input id="bsName" type="text" value="${esc(b.name)}"></div>
              <div class="field"><label for="bsNewPw">New Base Station Password (optional)</label><input id="bsNewPw" type="password" placeholder="Leave blank to keep current"></div>
              <label class="toggle-row"><span>Allow setup over WAN</span><input id="bsWAN" type="checkbox" ${b.allowSetupOverWAN ? "checked" : ""}></label>
            </div>
            <div class="group-card">
              <div class="group-title">Time and Diagnostics</div>
              <div class="field"><label for="bsTZ">Time Zone</label>
                <select id="bsTZ">${tzList.map(tz => `<option value="${esc(tz)}"${tz === selectedTZ ? " selected" : ""}>${esc(tz.replace(/_/g, " "))}</option>`).join("")}</select>
              </div>
              <div class="field"><label for="bsNTP">NTP Time Server</label><input id="bsNTP" type="text" value="${esc(b.ntpServer)}"></div>
              <label class="toggle-row"><span>Save diagnostics and usage information</span><input id="bsDiag" type="checkbox" ${b.saveDiagnosticsAndUsage ? "checked" : ""}></label>
            </div>`;
          footer.classList.remove("hidden");
          footer.innerHTML = `<span></span><button type="button" class="btn primary" onclick="stageCore()">Review Changes</button>`;
        }

        function renderInternet(area, footer, ds) {
          const net = ds.core.internet;
          area.innerHTML = `
            <div class="section-head">
              <h2>Internet</h2>
              <p>Configure how this base station obtains an IP address and resolves domain names.</p>
            </div>
            <div class="group-card">
              <div class="group-title">Connection Method</div>
              <div class="field"><label for="inMethod">Connect Using</label>
                <select id="inMethod">
                  <option value="dhcp"${net.connectionMethod === "dhcp" ? " selected" : ""}>DHCP (Automatic)</option>
                  <option value="staticIP"${net.connectionMethod === "staticIP" ? " selected" : ""}>Static IP</option>
                  <option value="pppoe"${net.connectionMethod === "pppoe" ? " selected" : ""}>PPPoE</option>
                </select>
              </div>
              <div class="field"><label for="inIP">IPv4 Address</label><input id="inIP" type="text" value="${esc(net.ipv4Address)}"></div>
              <div class="field"><label for="inMask">Subnet Mask</label><input id="inMask" type="text" value="${esc(net.subnetMask)}"></div>
              <div class="field"><label for="inRouter">Router Address</label><input id="inRouter" type="text" value="${esc(net.routerAddress)}"></div>
              <div class="field"><label for="inDNS">DNS Servers (comma-separated)</label><input id="inDNS" type="text" value="${esc((net.dnsServers || []).join(", "))}"></div>
              <div class="field"><label for="inDomain">Domain Name (optional)</label><input id="inDomain" type="text" value="${esc(net.domainName)}"></div>
              <div class="field"><label for="inIPv6">IPv6 Mode</label>
                <select id="inIPv6">
                  <option value="automatically"${net.ipv6Mode === "automatically" ? " selected" : ""}>Automatically</option>
                  <option value="manually"${net.ipv6Mode === "manually" ? " selected" : ""}>Manually</option>
                  <option value="linkLocalOnly"${net.ipv6Mode === "linkLocalOnly" ? " selected" : ""}>Link-Local Only</option>
                </select>
              </div>
            </div>`;
          footer.classList.remove("hidden");
          footer.innerHTML = `<span></span><button type="button" class="btn primary" onclick="stageCore()">Review Changes</button>`;
        }

        function renderWireless(area, footer, ds) {
          const w = ds.core.wireless;
          area.innerHTML = `
            <div class="section-head">
              <h2>Wireless</h2>
              <p>Choose Off for wired Ethernet AirPlay 2 setups, or Join to connect over Wi-Fi.</p>
            </div>
            <div class="group-card">
              <div class="group-title">Wireless Mode</div>
              <div class="field"><label for="wlMode">Network Mode</label>
                <select id="wlMode">
                  <option value="0"${w.networkMode === 0 ? " selected" : ""}>Off (Ethernet Only)</option>
                  <option value="1"${w.networkMode === 1 ? " selected" : ""}>Create a wireless network</option>
                  <option value="2"${w.networkMode === 2 ? " selected" : ""}>Join a wireless network</option>
                  <option value="3"${w.networkMode === 3 ? " selected" : ""}>Extend a wireless network</option>
                </select>
              </div>
              <div class="field"><label for="wlSSID">Network Name (SSID)</label><input id="wlSSID" type="text" value="${esc(w.ssid)}"></div>
              <div class="field"><label for="wlSec">Security</label>
                <select id="wlSec">
                  <option value="none"${w.securityMode === "none" ? " selected" : ""}>None</option>
                  <option value="wpa2Personal"${w.securityMode === "wpa2Personal" ? " selected" : ""}>WPA2 Personal</option>
                  <option value="wpaWpa2Personal"${w.securityMode === "wpaWpa2Personal" ? " selected" : ""}>WPA/WPA2 Personal</option>
                  <option value="wpa2Enterprise"${w.securityMode === "wpa2Enterprise" ? " selected" : ""}>WPA2 Enterprise</option>
                </select>
              </div>
              <div class="field"><label for="wlPass">Wireless Password (optional)</label><input id="wlPass" type="password" placeholder="8-63 characters"></div>
              <label class="toggle-row"><span>Create hidden network</span><input id="wlHidden" type="checkbox" ${w.hiddenNetwork ? "checked" : ""}></label>
            </div>`;
          footer.classList.remove("hidden");
          footer.innerHTML = `<span></span><button type="button" class="btn primary" onclick="stageCore()">Review Changes</button>`;
        }

        function renderNetwork(area, footer, ds) {
          const n = ds.core.network;
          area.innerHTML = `
            <div class="section-head">
              <h2>Network</h2>
              <p>Use Off (Bridge Mode) when your AirPort Express is connected to an existing main router.</p>
            </div>
            <div class="group-card">
              <div class="group-title">Router Mode</div>
              <div class="field"><label for="nwMode">Router Mode</label>
                <select id="nwMode">
                  <option value="0"${n.routerMode === 0 ? " selected" : ""}>Off (Bridge Mode)</option>
                  <option value="1"${n.routerMode === 1 ? " selected" : ""}>DHCP Only</option>
                  <option value="2"${n.routerMode === 2 ? " selected" : ""}>DHCP and NAT</option>
                </select>
              </div>
              <div class="field"><label for="nwStart">DHCP Range Start</label><input id="nwStart" type="text" value="${esc(n.dhcpRangeStart)}"></div>
              <div class="field"><label for="nwEnd">DHCP Range End</label><input id="nwEnd" type="text" value="${esc(n.dhcpRangeEnd)}"></div>
              <div class="field"><label for="nwLease">DHCP Lease (minutes)</label><input id="nwLease" type="number" min="10" max="10080" value="${esc(n.dhcpLeaseMinutes)}"></div>
              <label class="toggle-row"><span>Enable NAT Port Mapping Protocol</span><input id="nwNAT" type="checkbox" ${n.natPMPEnabled ? "checked" : ""}></label>
              <label class="toggle-row"><span>Enable IGMP Snooping</span><input id="nwIGMP" type="checkbox" ${n.igmpSnoopingEnabled ? "checked" : ""}></label>
            </div>
            <div class="group-card">
              <div class="group-title">Reservations, Port Mappings, and Access Control</div>
              <div class="kv-row"><span class="kv-key">DHCP Reservations</span><span class="kv-val">${n.dhcpReservationsCount}</span></div>
              <div class="kv-row"><span class="kv-key">Port Mapping Rules</span><span class="kv-val">${n.portMappingsCount}</span></div>
              <div class="kv-row"><span class="kv-key">Access Control Entries</span><span class="kv-val">${n.accessControlCount}</span></div>
            </div>`;
          footer.classList.remove("hidden");
          footer.innerHTML = `<span></span><button type="button" class="btn primary" onclick="stageCore()">Review Changes</button>`;
        }

        function fillRawEditor(key, val) {
          state.rawEditKey = key;
          state.rawEditValue = val === "[REDACTED]" ? "" : val;
          const kEl = document.getElementById("rawKeyInput");
          const vEl = document.getElementById("rawValInput");
          if (kEl) kEl.value = state.rawEditKey;
          if (vEl) { vEl.value = state.rawEditValue; vEl.focus(); }
        }

        function renderAdvanced(area, footer, ds) {
          const a = ds.advanced;
          const raw = ds.rawProperties || [];
          area.innerHTML = `
            <div class="section-head">
              <h2>Advanced Options</h2>
              <p>Power-user controls omitted from modern Apple AirPort Utility.</p>
            </div>
            <div class="group-card">
              <div class="group-title">SNMP and Remote Syslog</div>
              <label class="toggle-row"><span>Enable SNMP monitoring</span><input id="advSNMP" type="checkbox" ${a.snmpEnabled ? "checked" : ""}></label>
              <div class="field"><label for="advSNMPComm">Community string (optional)</label><input id="advSNMPComm" type="password" placeholder="Leave blank to keep current"></div>
              <label class="toggle-row"><span>Forward logs to remote syslog server</span><input id="advSyslog" type="checkbox" ${a.syslogEnabled ? "checked" : ""}></label>
              <div class="field"><label for="advSyslogHost">Syslog Server Host or IP</label><input id="advSyslogHost" type="text" value="${esc(a.syslogServerHost)}"></div>
              <div class="field"><label for="advLED">Status LED Behavior</label>
                <select id="advLED">
                  <option value="1"${a.statusLEDMode === 1 ? " selected" : ""}>Standard (Green/Amber)</option>
                  <option value="2"${a.statusLEDMode === 2 ? " selected" : ""}>Flash on Activity</option>
                  <option value="0"${a.statusLEDMode === 0 ? " selected" : ""}>Off</option>
                </select>
              </div>
            </div>
            <div class="group-card">
              <div class="group-title">Wireless Radio Tuning and Ethernet</div>
              <div class="field"><label for="advPower">Transmit Power (%)</label><input id="advPower" type="number" min="10" max="100" value="${esc(a.transmitPowerPercent)}"></div>
              <div class="field"><label for="advMcast">Multicast Rate (Mbps)</label><input id="advMcast" type="number" min="1" max="54" value="${esc(a.multicastRateMbps)}"></div>
              <label class="toggle-row"><span>Enable interference robustness</span><input id="advRobust" type="checkbox" ${a.interferenceRobustness ? "checked" : ""}></label>
              <div class="field"><label for="advEth">Ethernet Speed / Duplex</label><input id="advEth" type="text" value="${esc(a.ethernetSpeedDuplex)}"></div>
            </div>
            <div class="group-card">
              <button type="button" class="raw-toggle" onclick="state.showRawInspector=!state.showRawInspector;renderContent();">
                <span>Raw Configuration Property Inspector</span>
                <span class="field-hint">${raw.length} properties (${state.showRawInspector ? "Hide" : "Show"})</span>
              </button>
              ${state.showRawInspector ? `
                <p class="field-hint" style="margin:6px 0 8px;">Tap any property to load it into the editor below. Export a backup before editing raw keys.</p>
                <div class="raw-edit-bar">
                  <input id="rawKeyInput" type="text" maxlength="4" placeholder="Key" value="${esc(state.rawEditKey)}" aria-label="4-character property key">
                  <input id="rawValInput" type="text" placeholder="Value" value="${esc(state.rawEditValue)}" aria-label="Property value">
                  <button type="button" class="btn primary" onclick="stageRawEdit()">Stage Raw Edit</button>
                </div>
                <div style="margin-top:10px;">
                  ${raw.map(p => `
                    <button type="button" class="raw-item" onclick="fillRawEditor('${esc(p.key)}', '${esc(p.displayValue)}')">
                      <div class="raw-item-top">
                        <span><span class="raw-key">${esc(p.key)}</span> ${esc(p.label && p.label !== p.key ? p.label : "")} <span class="field-hint">${esc(p.typeName)}</span></span>
                        <span class="raw-val">${esc(p.displayValue)}</span>
                      </div>
                      ${p.summary ? `<div class="raw-desc">${esc(p.summary)}</div>` : ""}
                    </button>`).join("")}
                </div>` : ""}
            </div>`;
          footer.classList.remove("hidden");
          footer.innerHTML = `<span></span><button type="button" class="btn primary" onclick="stageAdvanced()">Review Advanced Changes</button>`;
        }

        function fwActionLabel(version, installed) {
          if (version === installed) return "Reflash";
          const a = version.split(".").map(Number);
          const b = installed.split(".").map(Number);
          for (let i = 0; i < Math.max(a.length, b.length); i++) {
            const x = a[i] || 0, y = b[i] || 0;
            if (x > y) return "Update";
            if (x < y) return "Downgrade";
          }
          return "Reflash";
        }

        function renderFirmware(area, footer, ds) {
          const s = ds.station;
          const v = state.firmwareVerification;
          const canInstall = ds.isAuthenticated && v && v.isModelCompatible && v.isIntegrityVerified && state.firmwareRiskAcknowledged && !state.isVerifyingFirmware;

          area.innerHTML = `
            <div class="section-head">
              <h2>Firmware Maintenance</h2>
              <p>Current version: ${esc(s.firmwareVersion)}</p>
            </div>
            <div class="callout danger">
              <strong>Warning:</strong> Never disconnect power during a firmware update. Export a backup before modifying firmware on ${esc(s.modelDisplayName)}.
            </div>
            <div class="group-card">
              <div class="group-title">Firmware Source</div>
              <div style="display:flex;gap:8px;flex-wrap:wrap;align-items:center;">
                <input id="fwUploadInput" type="file" accept=".basebinary" class="hidden" onchange="uploadFirmwareFile(this.files[0])">
                <button type="button" class="btn" onclick="document.getElementById('fwUploadInput').click()" ${state.isVerifyingFirmware ? "disabled" : ""}>Upload Local .basebinary</button>
                <button type="button" class="btn" onclick="checkFirmwareCatalog('${esc(s.modelIdentifier)}')" ${state.isVerifyingFirmware ? "disabled" : ""}>Check Official Catalog</button>
              </div>
              ${state.isVerifyingFirmware ? `<p class="field-hint" style="margin-top:10px;">Downloading and verifying firmware integrity...</p>` : ""}
            </div>
            ${state.firmwareCatalog.length ? `
              <div class="group-card">
                <div class="group-title">Official Apple Firmware Catalog</div>
                <p class="field-hint">Select a version to download and verify it before installing or reflashing.</p>
                ${state.firmwareCatalog.map(pkg => `
                  <button type="button" class="fw-row${state.selectedFirmwareVersion === pkg.version ? " selected" : ""}" onclick="verifyCatalogFirmware('${esc(s.modelIdentifier)}', '${esc(pkg.version)}')" ${state.isVerifyingFirmware ? "disabled" : ""}>
                    <span class="fw-row-meta">
                      <strong>Version ${esc(pkg.version)}</strong>
                      <span class="fw-badges">
                        ${pkg.isNewest ? `<span class="badge green">Newest</span>` : ""}
                        ${pkg.version === s.firmwareVersion ? `<span class="badge">Installed</span>` : ""}
                        <span class="badge">${fwActionLabel(pkg.version, s.firmwareVersion)}</span>
                      </span>
                    </span>
                    <span class="kv-val">${(pkg.sizeBytes / 1048576).toFixed(2)} MB</span>
                  </button>`).join("")}
              </div>` : ""}
            ${v ? `
              <div class="group-card">
                <div class="group-title">Verification Result</div>
                <div style="margin-bottom:6px;"><strong>Selected Version:</strong> ${esc(v.version)}</div>
                <div class="${v.isModelCompatible ? "verify-ok" : "verify-fail"}">${v.isModelCompatible ? "Hardware model matches" : "Hardware model mismatch"}</div>
                <div class="${v.isIntegrityVerified ? "verify-ok" : "verify-fail"}" style="margin-top:4px;">${v.isIntegrityVerified ? "File integrity verified" : "File integrity check failed"}</div>
                <p class="field-hint" style="margin-top:8px;">${esc(v.verificationSummary)}</p>
                <div class="field-hint" style="font-family:var(--mono);margin-top:6px;word-break:break-all;">SHA-256: ${esc(v.sha256Digest)}</div>
              </div>` : ""}
            <div class="group-card">
              <label class="toggle-row">
                <span>I understand the risks and confirm a backup has been saved.</span>
                <input type="checkbox" ${state.firmwareRiskAcknowledged ? "checked" : ""} onchange="state.firmwareRiskAcknowledged=this.checked;renderContent();">
              </label>
            </div>`;
          footer.classList.remove("hidden");
          footer.innerHTML = `<span></span><button type="button" class="btn danger" ${!canInstall ? "disabled" : ""} onclick="askFlashFirmware()">Install Verified Firmware</button>`;
        }

        function renderLayout(area) {
          const t = state.topology;
          if (!t) {
            area.innerHTML = `<div class="group-card">Loading network layout...</div>`;
            return;
          }
          area.innerHTML = `
            <div class="section-head">
              <h2>Network Layout</h2>
              <p>Live visual overview of discovered AirPort base stations.</p>
            </div>
            <div class="group-card topo-wrap">
              <div class="topo-node">
                <strong>${esc(t.rootNode.displayName)}</strong>
                <div class="status-row" style="justify-content:center;margin-top:6px;">
                  <span class="dot ${esc(t.rootNode.status)}"></span>
                  <span>${esc(t.rootNode.status)}</span>
                </div>
              </div>
              <div class="topo-grid">
                ${t.deviceNodes.length ? t.deviceNodes.map(n => {
                  const isWireless = n.connectionMedium === "wireless";
                  return `
                    <div style="display:flex;flex-direction:column;align-items:center;">
                      <div class="topo-link">
                        <div class="topo-line${isWireless ? " wireless" : ""}"></div>
                        <span class="badge">${isWireless ? "Wi-Fi" : "Ethernet"}</span>
                      </div>
                      <button type="button" class="topo-node" onclick="selectDevice('${esc(n.id)}')">
                        <strong>${esc(n.displayName)}</strong>
                        ${n.airPlaySpeakerName ? `<div class="device-card-sub">${esc(n.airPlaySpeakerName)}</div>` : ""}
                        <div class="device-card-sub">${esc(n.ipAddress || "")}</div>
                        <div class="status-row" style="justify-content:center;margin-top:6px;">
                          <span class="dot ${esc(n.status)}"></span>
                          <span>${esc(n.status)}</span>
                        </div>
                      </button>
                    </div>`;
                }).join("") : `<p class="field-hint">No base stations discovered yet.</p>`}
              </div>
            </div>`;
        }

        async function checkFirmwareCatalog(model) {
          try {
            state.firmwareCatalog = await api("/api/firmware/catalog?model=" + encodeURIComponent(model));
            renderContent();
            toast("Loaded " + state.firmwareCatalog.length + " firmware entries.", "success");
          } catch (ex) {
            toast(ex.message, "error");
          }
        }

        async function verifyCatalogFirmware(model, version) {
          state.selectedFirmwareVersion = version;
          state.isVerifyingFirmware = true;
          state.firmwareVerification = null;
          state.firmwareRiskAcknowledged = false;
          renderContent();
          try {
            const id = state.deviceState.station.id;
            const res = await api("/api/devices/" + encodeURIComponent(id) + "/firmware/verify-catalog", {
              method: "POST",
              body: JSON.stringify({ model, version })
            });
            state.firmwareVerification = res;
            toast(res.verificationSummary, res.isModelCompatible && res.isIntegrityVerified ? "success" : "error");
          } catch (ex) {
            toast(ex.message, "error");
          } finally {
            state.isVerifyingFirmware = false;
            renderContent();
          }
        }

        async function uploadFirmwareFile(file) {
          if (!file) return;
          state.selectedFirmwareVersion = null;
          state.isVerifyingFirmware = true;
          state.firmwareVerification = null;
          state.firmwareRiskAcknowledged = false;
          renderContent();
          try {
            const id = state.deviceState.station.id;
            const buf = await file.arrayBuffer();
            const res = await fetch("/api/devices/" + encodeURIComponent(id) + "/firmware/verify-upload", {
              method: "POST",
              credentials: "same-origin",
              headers: {
                "Content-Type": "application/octet-stream",
                "X-Filename": file.name
              },
              body: buf
            });
            const data = await res.json();
            if (!res.ok) throw new Error(data?.error?.userMessage || "Firmware verification failed.");
            state.firmwareVerification = data;
            toast(data.verificationSummary, data.isModelCompatible && data.isIntegrityVerified ? "success" : "error");
          } catch (ex) {
            toast(ex.message, "error");
          } finally {
            state.isVerifyingFirmware = false;
            renderContent();
          }
        }

        function askFlashFirmware() {
          const v = state.firmwareVerification;
          if (!v || !v.confirmationToken) return;
          document.getElementById("confirmDialogTitle").textContent = "Install Verified Firmware";
          document.getElementById("confirmDialogMessage").textContent = "Firmware " + v.version + " has been verified for this base station. Do not disconnect power during installation.";
          const btn = document.getElementById("confirmDialogActionBtn");
          btn.textContent = "Install Firmware";
          btn.onclick = async () => {
            document.getElementById("confirmDialog").close();
            try {
              const id = state.deviceState.station.id;
              await api("/api/devices/" + encodeURIComponent(id) + "/firmware/flash", {
                method: "POST",
                body: JSON.stringify({ confirmationToken: v.confirmationToken })
              });
              toast("Firmware " + v.version + " verified and staged for installation.", "success");
            } catch (ex) {
              toast(ex.message, "error");
            }
          };
          document.getElementById("confirmDialog").showModal();
        }

        async function stageRawEdit() {
          const key = (document.getElementById("rawKeyInput")?.value || "").trim();
          const value = document.getElementById("rawValInput")?.value ?? "";
          if (key.length !== 4) {
            toast("ACP property keys must be exactly 4 characters.", "error");
            return;
          }
          try {
            const id = state.deviceState.station.id;
            const cs = await api("/api/devices/" + encodeURIComponent(id) + "/stage-raw", {
              method: "POST",
              body: JSON.stringify({ key, value })
            });
            openReviewDialog(cs);
          } catch (ex) {
            toast(ex.message, "error");
          }
        }

        async function stageAirPlay() {
          const ap = {
            ...state.deviceState.airPlay,
            isEnabled: document.getElementById("apEnabled").checked,
            speakerName: document.getElementById("apName").value.trim(),
            allowOverWAN: document.getElementById("apWAN").checked,
            clearPassword: document.getElementById("apClearPw")?.checked || false,
            newPassword: document.getElementById("apNewPw").value || null
          };
          await sendStage("airPlay", { airPlay: ap });
        }

        async function stageCore() {
          const core = JSON.parse(JSON.stringify(state.deviceState.core));
          if (document.getElementById("bsName")) {
            core.baseStation.name = document.getElementById("bsName").value.trim();
            core.baseStation.newPassword = document.getElementById("bsNewPw").value || null;
            core.baseStation.allowSetupOverWAN = document.getElementById("bsWAN").checked;
            core.baseStation.timeZoneIdentifier = document.getElementById("bsTZ").value;
            core.baseStation.ntpServer = document.getElementById("bsNTP").value.trim();
            core.baseStation.saveDiagnosticsAndUsage = document.getElementById("bsDiag").checked;
          }
          if (document.getElementById("inMethod")) {
            core.internet.connectionMethod = document.getElementById("inMethod").value;
            core.internet.ipv4Address = document.getElementById("inIP").value.trim();
            core.internet.subnetMask = document.getElementById("inMask").value.trim();
            core.internet.routerAddress = document.getElementById("inRouter").value.trim();
            core.internet.dnsServers = document.getElementById("inDNS").value.split(",").map(s => s.trim()).filter(Boolean);
            core.internet.domainName = document.getElementById("inDomain").value.trim();
            core.internet.ipv6Mode = document.getElementById("inIPv6").value;
          }
          if (document.getElementById("wlMode")) {
            core.wireless.networkMode = Number(document.getElementById("wlMode").value);
            core.wireless.ssid = document.getElementById("wlSSID").value.trim();
            core.wireless.securityMode = document.getElementById("wlSec").value;
            core.wireless.passphrase = document.getElementById("wlPass").value || null;
            core.wireless.hiddenNetwork = document.getElementById("wlHidden").checked;
          }
          if (document.getElementById("nwMode")) {
            core.network.routerMode = Number(document.getElementById("nwMode").value);
            core.network.dhcpRangeStart = document.getElementById("nwStart").value.trim();
            core.network.dhcpRangeEnd = document.getElementById("nwEnd").value.trim();
            core.network.dhcpLeaseMinutes = Number(document.getElementById("nwLease").value) || 1440;
            core.network.natPMPEnabled = document.getElementById("nwNAT").checked;
            core.network.igmpSnoopingEnabled = document.getElementById("nwIGMP").checked;
          }
          await sendStage("core", { core });
        }

        async function stageAdvanced() {
          const advanced = {
            ...state.deviceState.advanced,
            snmpEnabled: document.getElementById("advSNMP").checked,
            snmpCommunity: document.getElementById("advSNMPComm").value || null,
            syslogEnabled: document.getElementById("advSyslog").checked,
            syslogServerHost: document.getElementById("advSyslogHost").value.trim(),
            statusLEDMode: Number(document.getElementById("advLED").value),
            transmitPowerPercent: Number(document.getElementById("advPower").value) || 100,
            multicastRateMbps: Number(document.getElementById("advMcast").value) || 11,
            interferenceRobustness: document.getElementById("advRobust").checked,
            ethernetSpeedDuplex: document.getElementById("advEth").value.trim()
          };
          await sendStage("advanced", { advanced });
        }

        function openReviewDialog(cs) {
          state.pendingChangeSet = cs;
          document.getElementById("reviewWarnings").innerHTML = (cs.warnings || []).map(w =>
            `<div class="callout warn"><strong>${esc(w.title)}:</strong> ${esc(w.message)}</div>`
          ).join("");
          document.getElementById("reviewDiffs").innerHTML = cs.diffs.map(d =>
            `<div class="diff-row"><strong>${esc(d.fieldLabel)}</strong><div class="field-hint">${esc(d.oldDisplayValue)} to ${esc(d.newDisplayValue)}</div></div>`
          ).join("");
          document.getElementById("reviewDialog").showModal();
        }

        async function sendStage(section, payload) {
          try {
            const id = state.deviceState.station.id;
            const cs = await api("/api/devices/" + encodeURIComponent(id) + "/stage", {
              method: "POST",
              body: JSON.stringify({ section, ...payload })
            });
            if (!cs.diffs || !cs.diffs.length) {
              toast("No settings have changed since the last read.", "info");
              return;
            }
            openReviewDialog(cs);
          } catch (ex) {
            toast(ex.message, "error");
          }
        }

        async function confirmApply() {
          const btn = document.getElementById("confirmApplyBtn");
          btn.disabled = true;
          btn.textContent = "Applying...";
          try {
            const id = state.deviceState.station.id;
            const cs = state.pendingChangeSet;
            const updated = await api("/api/devices/" + encodeURIComponent(id) + "/apply", {
              method: "POST",
              body: JSON.stringify({
                confirmationToken: cs.confirmationToken,
                baseSnapshotVersion: cs.baseSnapshotVersion
              })
            });
            state.deviceState = updated;
            document.getElementById("reviewDialog").close();
            renderContent();
            toast("Settings updated and verified.", "success");
          } catch (ex) {
            toast(ex.message, "error");
          } finally {
            btn.disabled = false;
            btn.textContent = "Apply Changes";
          }
        }

        async function exportBackup(format) {
          try {
            const id = state.deviceState.station.id;
            const res = await fetch("/api/devices/" + encodeURIComponent(id) + "/backup/export", {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify({ format })
            });
            if (!res.ok) throw new Error("Unable to export backup.");
            const blob = await res.blob();
            const a = document.createElement("a");
            a.href = URL.createObjectURL(blob);
            a.download = (state.deviceState.station.name || "airport").replace(/\s+/g, "-") + "." + format;
            a.click();
            URL.revokeObjectURL(a.href);
            toast("Backup exported (" + format + ").", "success");
          } catch (ex) {
            toast(ex.message, "error");
          }
        }

        function askMaintenance(kind) {
          const isRestart = kind === "restart";
          document.getElementById("confirmDialogTitle").textContent = isRestart ? "Restart Base Station" : "Restore Factory Defaults";
          document.getElementById("confirmDialogMessage").textContent = isRestart
            ? "AirPlay audio and network access will be interrupted briefly while the device restarts."
            : "This will erase all settings on this AirPort base station and restore factory defaults.";
          const btn = document.getElementById("confirmDialogActionBtn");
          btn.textContent = isRestart ? "Restart" : "Restore Defaults";
          btn.onclick = async () => {
            document.getElementById("confirmDialog").close();
            try {
              const id = state.deviceState.station.id;
              await api("/api/devices/" + encodeURIComponent(id) + "/" + kind, { method: "POST" });
              toast(isRestart ? "Restart command sent." : "Factory reset command sent.", "success");
            } catch (ex) {
              toast(ex.message, "error");
            }
          };
          document.getElementById("confirmDialog").showModal();
        }

        // Attempt auto-resume if session cookie is already valid.
        (async () => {
          try {
            await api("/api/auth/session");
            showApp();
            await loadDevices();
          } catch {
            showLogin();
          }
        })();
      </script>
    </body>
    </html>
    """#
}
