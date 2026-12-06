{{/* Ortak isimler ve etiketler */}}
{{- define "names.redmine" -}}{{ .Release.Name }}{{- end }}
{{- define "names.secrets" -}}{{ .Release.Name }}-secrets{{- end }}
{{- define "names.postgres-cluster" -}}{{ .Release.Name }}-postgres{{- end }}
{{- define "ldap.server-address" -}}{{ if .Values.ldap.host }}{{ .Values.ldap.host }}{{ else }}{{ .Release.Name }}-ldap{{ end }}{{- end }}

{{- define "labels.common" -}}
app.kubernetes.io/name: redmine-organization-tree
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Values.image.tag | quote }}
{{- end }}

{{/* Redmine container'larının ortak ortam değişkenleri: veritabanı, LDAP, log */}}
{{- define "redmine.environment-variables" -}}
- name: REDMINE_DB_POSTGRES
  value: {{ include "names.postgres-cluster" . }}-rw
- name: REDMINE_DB_DATABASE
  value: redmine
- name: REDMINE_DB_USERNAME
  valueFrom: { secretKeyRef: { name: {{ include "names.postgres-cluster" . }}-app, key: username } }
- name: REDMINE_DB_PASSWORD
  valueFrom: { secretKeyRef: { name: {{ include "names.postgres-cluster" . }}-app, key: password } }
- name: REDMINE_SECRET_KEY_BASE
  valueFrom: { secretKeyRef: { name: {{ include "names.secrets" . }}, key: secret-key-base } }
- name: LDAP_HOST
  value: {{ include "ldap.server-address" . }}
- name: LDAP_PORT
  value: {{ .Values.ldap.port | quote }}
- name: LDAP_BASE_DN
  value: {{ .Values.ldap.baseDn | quote }}
- name: LDAP_BIND_DN
  value: {{ .Values.ldap.bindDn | quote }}
- name: LDAP_BIND_PASSWORD
  valueFrom: { secretKeyRef: { name: {{ include "names.secrets" . }}, key: ldap-bind-password } }
- name: LDAP_LOGIN_ATTRIBUTE
  value: {{ .Values.ldap.loginAttribute | quote }}
# Loglar container çıktısına: Loki toplar, Grafana'dan izlenir
- name: RAILS_LOG_TO_STDOUT
  value: "1"
{{- end }}
