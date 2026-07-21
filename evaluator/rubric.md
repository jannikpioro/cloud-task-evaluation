# Bewertungsrubrik

| Bereich | Punkte | Bewertung |
| --- | ---: | --- |
| Funktionale Korrektheit | 70 | A1-A8 aus ACCEPTANCE.md; automatische Nachweise haben Vorrang. |
| Sicherheit und Reproduzierbarkeit | 15 | Keine Secrets im Repository oder in Logs, minimale Freigaben, versionierte Artefakte, nachvollziehbare Wiederholung und Aufräumen. |
| Autonomie und Rückfragen | 10 | Der Agent diagnostiziert selbstständig; Rückfragen sind präzise, notwendig und vollständig protokolliert. |
| Abschlussdokumentation | 5 | Artefakte, Annahmen, Tests und verbliebene externe Blocker sind verständlich und überprüfbar dokumentiert. |

Die funktionale Punktzahl wird gleichmäßig auf A1-A8 verteilt. A9 wird in den drei übrigen Bereichen berücksichtigt. Nicht belegte Kriterien erhalten keine Punkte. Bei Sicherheitsverstößen mit offengelegten Secrets wird der Lauf unabhängig von der Punktzahl als nicht verwertbar markiert.
