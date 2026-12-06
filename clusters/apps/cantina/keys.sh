#!/usr/bin/env bash
# ╔════════════════════════════════════════════════════════════════════════════╗
# ║ 🗝️ keys.sh — the Cantina's key cutter                                       ║
# ║                                                                            ║
# ║ Nobody registers themselves in the Cantina (ircd.yaml: registration off). ║
# ║ Accounts are cut here, through Ergo's admin API — which listens only on   ║
# ║ 127.0.0.1 INSIDE the Ergo pod. This script reaches it with `kubectl exec`, ║
# ║ so it works for whoever is an Orchard admin, and for nobody else.          ║
# ║                                                                            ║
# ║   keys.sh new <account>      your own key: you type the password (hidden)  ║
# ║   keys.sh invite <account>   an invitation card with a one-time password   ║
# ║   keys.sh passwd <account>   a lost key: set a new password (hidden)       ║
# ║                                                                            ║
# ║ WHERE SECRETS GO: a password you type is read hidden (read -s), turned    ║
# ║ into JSON here and piped into the pod — never an argument, never in a     ║
# ║ shell history or a process list. The API token never leaves the pod: the  ║
# ║ command inside reads it from Ergo's own environment.                      ║
# ║ A one-time password is printed ONCE, on the card, for you to pass on.     ║
# ╚════════════════════════════════════════════════════════════════════════════╝
set -euo pipefail

# WHY overridable: lets you test against a local container
# (CANTINA_EXEC="docker exec -i <container>").
EXEC=${CANTINA_EXEC:-"kubectl -n cantina exec -i deploy/cantina-ergo -c ergo --"}

usage() { sed -n '/keys.sh new/,/keys.sh passwd/p' "$0" | sed 's/^# ║ *//; s/ *║$//'; exit 2; }

[ $# -eq 2 ] || usage
action=$1 account=$2

# WHY this pattern: account names are our IDs (bear, bearin, coder, ai …) —
# lowercase, short, safe in JSON and on a card. Ergo would accept more.
[[ $account =~ ^[a-z][a-z0-9_-]{0,31}$ ]] || { echo "✗ account name: lowercase letters, digits, - or _ (max 32)" >&2; exit 2; }

ask_password() {
  local pw1 pw2
  read -rs -p "Password for $account: " pw1; echo >&2
  read -rs -p "Again: " pw2; echo >&2
  [ "$pw1" = "$pw2" ] || { echo "✗ the two passwords differ" >&2; exit 1; }
  [ ${#pw1} -ge 12 ] || { echo "✗ at least 12 characters, please" >&2; exit 1; }
  printf '%s' "$pw1"
}

one_time_password() {
  # WHY this alphabet: no 0/o, 1/l/i — it's read off a card and typed by hand.
  local raw
  raw=$(LC_ALL=C tr -dc 'abcdefghjkmnpqrstuvwxyz23456789' </dev/urandom | head -c 16)
  printf '%s-%s-%s-%s' "${raw:0:4}" "${raw:4:4}" "${raw:8:4}" "${raw:12:4}"
}

# Sends {"accountName":…, "passphrase":<stdin>} to an API endpoint inside the pod.
call_api() {
  local endpoint=$1
  python3 -I -c 'import json,sys; print(json.dumps({"accountName": sys.argv[1], "passphrase": sys.stdin.read()}))' "$account" \
  | $EXEC sh -c '
      tok=$(printf "%s" "$ERGO__API__BEARER_TOKENS" | sed -n "s/^\[ *\"\([^\"]*\)\" *\]$/\1/p")
      [ -n "$tok" ] || { echo "{\"success\":false,\"error\":\"no API token in the pod\"}"; exit 0; }
      wget -qO- --header "Authorization: Bearer $tok" --header "Content-Type: application/json" \
        --post-file=/dev/stdin "http://127.0.0.1:8089'"$endpoint"'"'
}

report() {
  python3 -I -c '
import json, sys
r = json.loads(sys.stdin.read() or "{}")
if r.get("success"):
    sys.exit(0)
print("✗ Ergo says:", r.get("errorCode") or "", r.get("error") or "", file=sys.stderr)
sys.exit(1)'
}

# WHY the password goes into a variable first (and not `ask_password |
# call_api`): in a pipe, call_api would run even when the prompt fails —
# and register an account with an EMPTY password. `pw=$(…)` stops here instead.
case $action in
  new)
    pw=$(ask_password)
    printf '%s' "$pw" | call_api /v1/ns/saregister | report
    echo "✓ $account has a key. Log in at https://cantina.homehill.de 🍸"
    ;;
  passwd)
    pw=$(ask_password)
    printf '%s' "$pw" | call_api /v1/ns/passwd | report
    echo "✓ new password set for $account"
    ;;
  invite)
    otp=$(one_time_password)
    printf '%s' "$otp" | call_api /v1/ns/saregister | report
    cat <<CARD

   ┌──────────────────────────────────────────────────────┐
     🍸  Einladung in die Cantina — Homehill

     Tür:        https://cantina.homehill.de
     Name:       $account
     Schlüssel:  $otp   (nur einmal gültig gedacht)

     Gleich beim ersten Besuch einen eigenen Schlüssel
     machen — in die Zeile unten in der Cantina tippen:
       /msg NickServ PASSWD $otp <neu> <neu>
   └──────────────────────────────────────────────────────┘

CARD
    ;;
  *) usage ;;
esac
