#!/bin/bash
# Refuse to release a commit that main's CI did not verify (#1566).
#
#   REPO=getfoulee/foulee SHA=<tagged commit> tools/release_gate.sh
#
# Two conditions, checked through the GitHub API (`gh`, GH_TOKEN):
#
#   1. The commit is on main: a tag pushed from a branch never ships.
#   2. The commit was verified: the « Apple » job of CI (the builds, the
#      iPhone and watch tests, the dead-code scan) passed on it, or it carries
#      the commit status « Local check », which `tools/attest_local_check.sh`
#      posts when the same list passed on a Mac (#1696). A commit that did
#      not touch the app has the job skipped: the gate then reads the commit
#      before it, back to the last one where the job ran. A job still queued
#      or running is waited for, WAIT_MINUTES at most (160 by default: the job
#      may take 150), unless the commit is attested.
#
# DEROGATION, when set, replaces the second condition with its text, written
# in the run's log and summary: for the day the macOS runners are down and
# `tools/check_build.sh --periphery --tests` passed on a Mac (ADR 0039). The
# first condition has no derogation.
set -euo pipefail

: "${REPO:?REPO is required (owner/name)}"
: "${SHA:?SHA is required (the tagged commit)}"
WAIT_MINUTES="${WAIT_MINUTES:-160}"
HISTORY=30

fail() {
  echo "::error title=Release gate::$1"
  exit 1
}

note() {
  echo "$1"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    echo "$1" >> "$GITHUB_STEP_SUMMARY"
  fi
}

# "behind" or "identical": every commit of the tag is already in main.
position="$(gh api "repos/$REPO/compare/main...$SHA" --jq .status)" \
  || fail "Le commit $SHA est inconnu de $REPO."
case "$position" in
  behind | identical) ;;
  *) fail "Le commit $SHA n'est pas dans main (« $position »). Une version part d'un commit de main." ;;
esac

if [ -n "${DEROGATION:-}" ]; then
  note "Dérogation : la CI de main n'est pas consultée pour $SHA. Motif : $DEROGATION"
  exit 0
fi

# The newest run of the « Apple » job on a commit: "success", "skipped",
# "failure", "cancelled"…, "pending" while it is queued or running, "none"
# when CI never started it there.
apple_state() {
  gh api "repos/$REPO/commits/$1/check-runs?check_name=Apple&per_page=100" --jq '
    .check_runs | sort_by(.started_at) | last
    | if . == null then "none" elif .status != "completed" then "pending" else .conclusion end'
}

# The newest « Local check » status of a commit: "success <login>:
# <description>", or "none". GitHub lists a commit's statuses newest first.
local_check() {
  gh api "repos/$REPO/commits/$1/statuses?per_page=100" --jq '
    [.[] | select(.context == "Local check")] | first
    | if . == null or .state != "success" then "none"
      else "success \(.creator.login) : \(.description)" end'
}

deadline=$(( $(date +%s) + WAIT_MINUTES * 60 ))
commits="$(gh api "repos/$REPO/commits?sha=$SHA&per_page=$HISTORY" --jq '.[].sha')"

for commit in $commits; do
  attested="$(local_check "$commit" || echo none)"
  if [ "$attested" != none ]; then
    note "Vérifié : contrôle local attesté sur $commit par ${attested#success }."
    exit 0
  fi
  while true; do
    state="$(apple_state "$commit")"
    [ "$state" = pending ] || break
    if [ "$(date +%s)" -ge "$deadline" ]; then
      fail "Le job « Apple » de $commit n'a pas fini en $WAIT_MINUTES min. Relancer ce job de release quand la CI de main est verte."
    fi
    echo "« Apple » tourne encore sur $commit, nouvelle lecture dans une minute."
    sleep 60
  done
  case "$state" in
    success)
      note "Vérifié : le job « Apple » de la CI est vert sur $commit."
      exit 0
      ;;
    skipped)
      echo "$commit ne touche pas l'app (« Apple » sauté), lecture du commit précédent."
      ;;
    *)
      fail "Le job « Apple » de la CI est « $state » sur $commit. Corriger main ou relancer sa CI, puis relancer ce job. Tests complets passés sur un Mac : attester le commit avec tools/attest_local_check.sh, puis relancer ce job (docs/RELEASE.md)."
      ;;
  esac
done

fail "Aucun des $HISTORY derniers commits n'a de job « Apple » terminé."
