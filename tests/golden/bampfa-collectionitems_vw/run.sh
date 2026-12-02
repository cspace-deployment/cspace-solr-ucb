# shellcheck shell=bash
# bampfa_collectionitems_vw.sh (the BAM-view extract) with stand-ins for psql, mail and date: a query that
# succeeds is fixed up, gzipped and mailed to BAMPFA_CONTACT; a query that fails (as when it hit the
# statement timeout, issue #30) mails psql's error to SUPPORT_CONTACT, never the museum, and exits non-zero.

mkdir -p bin home/solrdatasources/bampfa
# psql stand-in: writes two @@-separated rows to the -o file, or fails like a statement timeout
cat > bin/psql <<'STUB'
#!/usr/bin/env bash
out=""
while [[ $# -gt 0 ]]; do
  if [[ "$1" == "-o" ]]; then out="$2"; shift; fi
  shift
done
if [[ "$(cat "$HOME/scenario.txt")" == "timeout" ]]; then
  : > "${out}"
  echo "ERROR:  canceling statement due to statement timeout" >&2
  exit 1
fi
printf 'objectcsid|idnumber|title@@csid-001|obj-01|Title\r\nwith a line break@@csid-002|obj-02|Title B@@' > "${out}"
STUB
# shellcheck disable=SC2016  # expanded by the stand-in, not here
printf '#!/bin/sh\n{ echo "mail $*"; cat; } >> "$HOME/mail.txt"\n' > bin/mail
printf '#!/bin/sh\necho DATE\n' > bin/date
chmod +x bin/*
cat > home/pipeline-config.sh <<'CONFIG'
export BAMPFA_SERVER="db.example.edu port=5432"
export BAMPFA_USER="reader_bampfa"
export BAMPFA_CONTACT="bampfa-contact@example.edu"
export SUPPORT_CONTACT="support@example.edu"
CONFIG

extract() {
  echo "== $1"
  echo "$1" > home/scenario.txt
  PATH="${PWD}/bin:${PATH}" HOME="${PWD}/home" bash "$REPO/bampfa/bampfa_collectionitems_vw.sh" bampfa 2> /dev/null
  echo "exit $?"
}

extract ok
gzip -dc home/solrdatasources/bampfa/bampfa_collectionitems_vw.tab.gz
extract timeout
echo "== mail"
cat home/mail.txt
