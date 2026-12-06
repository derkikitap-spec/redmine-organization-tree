{{/*
Bütün şablonların ortak kullandığı tanımlar: kaynak adları, etiketler ve Redmine'ın ortam değişkenleri.
Release adı "redmine" ise kaynaklar: redmine, redmine-postgres, redmine-demo-ldap-server, redmine-secrets ...
*/}}

{{- define "resource-name.redmine" -}}{{ .Release.Name }}{{- end }}
{{- define "resource-name.secrets" -}}{{ .Release.Name }}-secrets{{- end }}
{{- define "resource-name.postgres-cluster" -}}{{ .Release.Name }}-postgres{{- end }}
{{- define "resource-name.demo-ldap-server" -}}{{ .Release.Name }}-demo-ldap-server{{- end }}

{{/* Senkronun ve girişin bağlandığı LDAP sunucusu: kurumun AD'si verilmişse o, yoksa demo LDAP sunucusu */}}
{{- define "ldap-server-address" -}}
{{- if .Values.companyLdapServer.address }}{{ .Values.companyLdapServer.address }}{{ else }}{{ include "resource-name.demo-ldap-server" . }}{{ end -}}
{{- end }}

{{- define "labels.common-to-all-resources" -}}
app.kubernetes.io/name: redmine-organization-tree
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Values.redmine.image.tag | quote }}
{{- end }}

{{/* Redmine imajından çalışan container'ların (Redmine pod'u, senkron CronJob'u) ortak ortam değişkenleri */}}
{{- define "redmine.environment-variables" -}}
# Veritabanı: CloudNativePG'nin ürettiği adres, kullanıcı ve şifre
- name: REDMINE_DB_POSTGRES
  value: {{ include "resource-name.postgres-cluster" . }}-rw
- name: REDMINE_DB_DATABASE
  value: redmine
- name: REDMINE_DB_USERNAME
  valueFrom: { secretKeyRef: { name: {{ include "resource-name.postgres-cluster" . }}-app, key: username } }
- name: REDMINE_DB_PASSWORD
  valueFrom: { secretKeyRef: { name: {{ include "resource-name.postgres-cluster" . }}-app, key: password } }
# Redmine'ın oturum çerezlerini imzaladığı gizli anahtar
- name: REDMINE_SECRET_KEY_BASE
  valueFrom: { secretKeyRef: { name: {{ include "resource-name.secrets" . }}, key: redmine-secret-key-base } }
# LDAP: giriş ve senkron bu ayarlarla yapılır (rake redmine_organization_tree:setup_ldap_connection)
- name: LDAP_HOST
  value: {{ include "ldap-server-address" . }}
- name: LDAP_PORT
  value: {{ .Values.companyLdapServer.port | quote }}
- name: LDAP_BASE_DN
  value: {{ .Values.companyLdapServer.usersSearchBase | quote }}
- name: LDAP_BIND_DN
  value: {{ .Values.companyLdapServer.readonlyAccount | quote }}
- name: LDAP_BIND_PASSWORD
  valueFrom: { secretKeyRef: { name: {{ include "resource-name.secrets" . }}, key: ldap-readonly-account-password } }
- name: LDAP_LOGIN_ATTRIBUTE
  value: {{ .Values.companyLdapServer.usernameAttribute | quote }}
# Loglar container çıktısına: Loki toplar, Grafana'dan izlenir
- name: RAILS_LOG_TO_STDOUT
  value: "1"
{{- end }}
