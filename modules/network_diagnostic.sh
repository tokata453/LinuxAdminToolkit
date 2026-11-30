#!/usr/bin/env bash
# network_diagnostic.sh - connectivity checks (ping, DNS, HTTPS) and a
# listening-port inventory. Targets come from PING_TARGET,
# DNS_TEST_DOMAIN and WEB_TEST_URL in config/settings.conf. curl is
# optional; without it the web check reports SKIPPED_OR_FAIL.

# Runs ping/DNS/HTTPS connectivity checks and counts listening ports,
# printing a PASS/FAIL summary line for each.
network_diagnostic_summary() {
  # One variable per test result, plus the open-port count.
  local ping_result dns_result web_result ports
  # -c 1 sends one packet, -W 2 waits at most 2 seconds; output is hidden and only the exit status is used.
  if ping -c 1 -W 2 "$PING_TARGET" >/dev/null 2>&1; then ping_result=PASS; else ping_result=FAIL; fi
  # getent uses the system resolver (same path as real programs), so this tests real DNS.
  if getent hosts "$DNS_TEST_DOMAIN" >/dev/null 2>&1; then dns_result=PASS; else dns_result=FAIL; fi
  # -f fail on HTTP errors, -s silent, -I headers only, --max-time 8 prevents hanging. Missing curl or a failure means SKIPPED_OR_FAIL.
  if require_command curl && curl --max-time 8 -fsI "$WEB_TEST_URL" >/dev/null 2>&1; then web_result=PASS; else web_result=SKIPPED_OR_FAIL; fi
  # ss -tuln = TCP/UDP, listening, numeric. awk counts the rows after the header line (NR>1); count+0 prints 0 when empty.
  ports="$(ss -tuln 2>/dev/null | awk 'NR>1 {count++} END {print count+0}')" || ports=0
  # Print all four results in a fixed format.
  printf 'External Ping: %s\nDNS Resolution: %s\nWeb Connectivity: %s\nListening Ports: %s\n' "$ping_result" "$dns_result" "$web_result" "$ports"
}

# Displays the full Network Diagnostics menu screen: addresses, routes,
# the connectivity summary, and listening ports.
network_diagnostic_menu() {
  # Screen title.
  printf '\n=== Network Diagnostics ===\n'
  # ip -brief gives a compact view; falls back to 'hostname -I' on systems without it.
  printf '\nAddresses:\n'; ip -brief addr 2>/dev/null || hostname -I
  # Routing table (default gateway etc.); '|| true' keeps going if unavailable.
  printf '\nRoutes:\n'; ip route 2>/dev/null || true
  # Reuse the summary function so the menu and the report always agree.
  printf '\nDiagnostic summary:\n'; network_diagnostic_summary
  # Full listening-socket table; warn if 'ss' is missing.
  printf '\nListening ports:\n'; ss -tuln 2>/dev/null || warn "ss is unavailable."
}