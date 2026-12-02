#!/bin/bash -x
#
# script to extract data from the 'special BAMPFA view' and email it to those who need it.
#
date
source ${HOME}/pipeline-config.sh
TENANT=$1
cd ${HOME}/solrdatasources/${TENANT}
SERVER="${BAMPFA_SERVER}"
USERNAME="${BAMPFA_USER}"
DATABASE="${TENANT}_domain_${TENANT}"
CONNECTSTRING="host=$SERVER dbname=$DATABASE sslmode=prefer"
CONTACT="${BAMPFA_CONTACT}"
##############################################################################
#
##############################################################################
PSQL_ERRORS="$(mktemp)"
trap 'rm -f "${PSQL_ERRORS}"' EXIT
time psql -R"@@" -A -U $USERNAME -d "$CONNECTSTRING"  -c "select * from utils.${TENANT}_collectionitems_vw order by sortobjectnumber" -o ${TENANT}_collectionitems_vw.tab 2> "${PSQL_ERRORS}"
PSQL_STATUS=$?
cat "${PSQL_ERRORS}" >&2
# if the query fails (e.g. it hits the statement timeout, issue #30), the extract is empty or partial:
# mail the error to SUPPORT_CONTACT instead, never the museum's contact, and stop.
if [[ ${PSQL_STATUS} -ne 0 ]]; then
  echo "BAM view extract for ${TENANT} failed: psql exited ${PSQL_STATUS}; nothing mailed to ${TENANT}'s contact"
  # shellcheck disable=SC2086  # the contacts may be several addresses
  mail -r "cspace-support@lists.berkeley.edu" -s "PROBLEM ${TENANT} BAM view extract failed (psql exit ${PSQL_STATUS})" -- ${SUPPORT_CONTACT} < "${PSQL_ERRORS}"
  date
  exit ${PSQL_STATUS}
fi
# some fix up required, alas: data from cspace is dirty: contain csv delimiters, newlines, etc. that's why we used @@ as temporary record separator
time perl -i -pe 's/[\r\n]/ /g;s/\@\@/\n/g;s/\|/\t/g;' ${TENANT}_collectionitems_vw.tab
rm -f ${TENANT}_collectionitems_vw.tab.gz
gzip ${TENANT}_collectionitems_vw.tab
mail -A ${TENANT}_collectionitems_vw.tab.gz -r "cspace-support@lists.berkeley.edu" -s "${TENANT}_collectionitems_vw.csv.gz" -- ${CONTACT} < /dev/null
#
date
