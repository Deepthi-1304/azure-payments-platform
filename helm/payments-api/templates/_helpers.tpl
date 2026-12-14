{{- define "payments-api.labels" -}}
app.kubernetes.io/name: payments-api
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Values.image.tag | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}
{{- define "payments-api.selector" -}}
app.kubernetes.io/name: payments-api
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}
