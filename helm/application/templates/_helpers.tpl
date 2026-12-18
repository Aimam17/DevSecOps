{{- define "app.labels" -}}
app.kubernetes.io/name: {{ .Values.name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: devsecops-framework
tags.datadoghq.com/service: {{ .Values.name }}
tags.datadoghq.com/env: {{ .Values.environment }}
tags.datadoghq.com/version: {{ .Chart.AppVersion | quote }}
{{- end -}}

{{- define "app.image" -}}
{{- if not .Values.image.digest -}}{{- fail "image.digest is required: deploy the signed digest, never a tag" -}}{{- end -}}
{{ .Values.image.repository }}@{{ .Values.image.digest }}
{{- end -}}

{{- define "app.podTemplate" -}}
metadata:
  labels:
    app: {{ .Values.name }}
    {{- include "app.labels" . | nindent 4 }}
    admission.datadoghq.com/enabled: "true"
  {{- if .Values.vault.enabled }}
  annotations:
    vault.hashicorp.com/agent-inject: "true"
    vault.hashicorp.com/role: {{ .Values.vault.role | quote }}
    vault.hashicorp.com/agent-inject-secret-app.env: {{ .Values.vault.secretPath | quote }}
  {{- end }}
spec:
  serviceAccountName: {{ .Values.name }}
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
    runAsGroup: 10001
    seccompProfile: { type: RuntimeDefault }
  topologySpreadConstraints:
    - maxSkew: 1
      topologyKey: topology.kubernetes.io/zone
      whenUnsatisfiable: ScheduleAnyway
      labelSelector: { matchLabels: { app: {{ .Values.name }} } }
  containers:
    - name: app
      image: {{ include "app.image" . }}
      ports: [{ name: http, containerPort: {{ .Values.port }} }]
      env:
        - { name: DD_LOGS_INJECTION, value: "true" }
      resources: {{- toYaml .Values.resources | nindent 8 }}
      securityContext:
        allowPrivilegeEscalation: false
        readOnlyRootFilesystem: true
        capabilities: { drop: [ALL] }
      readinessProbe: { httpGet: { path: /readyz, port: http }, periodSeconds: 5 }
      livenessProbe: { httpGet: { path: /healthz, port: http }, periodSeconds: 10 }
      volumeMounts: [{ name: tmp, mountPath: /tmp }]
  volumes:
    - name: tmp
      emptyDir: { sizeLimit: 64Mi }
{{- end -}}
