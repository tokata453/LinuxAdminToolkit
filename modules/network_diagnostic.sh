#!/usr/bin/env bash

# Runs ping/DNS/HTTPS connectivity checks and counts listening ports,
# printing a PASS/FAIL summary line for each.
network_diagnostic_summary() {
  local ping_result dns_result web_result ports
  if ping -c 1 -W 2 "$PING_TARGET" >/dev/null 2>&1; then ping_result=PASS; else ping_result=FAIL; fi
  if getent hosts "$DNS_TEST_DOMAIN" >/dev/null 2>&1; then dns_result=PASS; else dns_result=FAIL; fi
  if require_command curl && curl --max-time 8 -fsI "$WEB_TEST_URL" >/dev/null 2>&1; then web_result=PASS; else web_result=SKIPPED_OR_FAIL; fi
  ports="$(ss -tuln 2>/dev/null | awk 'NR>1 {count++} END {print count+0}')" || ports=0
  printf 'External Ping: %s\nDNS Resolution: %s\nWeb Connectivity: %s\nListening Ports: %s\n' "$ping_result" "$dns_result" "$web_result" "$ports"
}

# Displays the full Network Diagnostics menu screen: addresses, routes,
# the connectivity summary, and listening ports.
network_diagnostic_menu() {
  printf '\n=== Network Diagnostics ===\n'
  printf '\nAddresses:\n'; ip -brief addr 2>/dev/null || hostname -I
  printf '\nRoutes:\n'; ip route 2>/dev/null || true
  printf '\nDiagnostic summary:\n'; network_diagnostic_summary
  printf '\nListening ports:\n'; ss -tuln 2>/dev/null || warn "ss is unavailable."
}
