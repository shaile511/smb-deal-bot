{{- define "smb-deal-bot.labels" -}}
app.kubernetes.io/part-of: smb-deal-bot
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end -}}

{{/*
Image reference for a service: its own tag if set, else the chart-wide imageTag (a commit SHA).
Usage: {{ include "smb-deal-bot.image" (dict "root" . "image" .Values.leadRadar.image) }}
*/}}
{{- define "smb-deal-bot.image" -}}
{{- $tag := .image.tag | default .root.Values.imageTag | required "Set imageTag to the git commit SHA to deploy, e.g. --set imageTag=$(git rev-parse HEAD)" -}}
{{- printf "%s:%s" .image.repository $tag -}}
{{- end -}}
