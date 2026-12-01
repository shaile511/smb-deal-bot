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

{{/*
Pod-level hardening for the app pods and their jobs. Meets the Kubernetes "restricted" Pod Security Standard.
UID 10001 matches the USER in each service's Dockerfile.
*/}}
{{- define "smb-deal-bot.podSecurity" -}}
automountServiceAccountToken: false
securityContext:
  runAsNonRoot: true
  runAsUser: 10001
  runAsGroup: 10001
  fsGroup: 10001
  seccompProfile:
    type: RuntimeDefault
{{- end -}}

{{/* Container-level hardening: no privilege escalation, no Linux capabilities, read-only image filesystem. */}}
{{- define "smb-deal-bot.containerSecurity" -}}
securityContext:
  allowPrivilegeEscalation: false
  readOnlyRootFilesystem: true
  capabilities:
    drop: ["ALL"]
{{- end -}}

{{/* With a read-only filesystem, /tmp is the one writable place (a per-pod scratch volume). HOME points there
so Streamlit can keep its small state files. */}}
{{- define "smb-deal-bot.tmpEnv" -}}
- name: HOME
  value: /tmp
{{- end -}}
{{- define "smb-deal-bot.tmpMount" -}}
volumeMounts:
  - name: tmp
    mountPath: /tmp
{{- end -}}
{{- define "smb-deal-bot.tmpVolume" -}}
volumes:
  - name: tmp
    emptyDir:
      sizeLimit: 64Mi
{{- end -}}
