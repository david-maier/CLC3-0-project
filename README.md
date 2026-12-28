# Projekt-Proposal: Cloud-Native Deployment & GitOps-Pipeline

**Team:** Andreas Neubauer, David Maier

## 1. Projektziel & Architektur

Im Rahmen dieses Projekts wird eine einfache Web-Applikation – bestehend aus einem einfachen Frontend und einem Backend mit einer Datenbank (z. B. ein minimalistisches Forum zum Erstellen, Anzeigen und Bearbeiten von Beiträgen; wird noch im Laufe des Projektes festgelegt) – entwickelt. Da der Schwerpunkt klar auf den DevOps-, Automatisierungs- und Betriebsprozessen sowie der Observability liegt, bleibt die Fachlogik der Anwendung bewusst kompakt. Das Ziel des Projektes ist es also, ein End-to-End-Deployment einer einfachen Web-Applikation umzusetzen.

Neu entwickelt werden die Web-Applikation selbst, die Dockerfiles, der Terraform-Code, die Kubernetes-Manifeste, die GitHub-Actions-Workflows sowie die ArgoCD- und Dynatrace-Konfiguration. Bereits vorhanden sind die genutzten Managed Services und Tools (AWS EKS/ECR, Terraform, ArgoCD, Ingress Controller, cert-manager, Dynatrace). Diese werden nicht entwickelt, sondern integriert und konfiguriert.

**Architekturdiagramm:**

![Architekturdiagramm](assets/architektur.svg)

## 2. Infrastruktur & Automatisierung

Die gesamte Systemlandschaft wird auf Amazon Web Services (AWS) betrieben. Dafür werden die Credits des AWS Free Tier genutzt. Da EKS nicht kostenlos ist, wird der Cluster nur für Tests und Demos hochgefahren und danach wieder vollständig abgebaut. Die Bereitstellung der Cloud-Ressourcen erfolgt vollständig deklarativ nach dem Infrastructure-as-Code-Prinzip (IaC) mittels Terraform.

Die containerisierte Anwendung läuft in einem EKS-Cluster (Amazon Elastic Kubernetes Service) und wird über einen Ingress Controller (Reverse Proxy) inklusive automatischer TLS-Verschlüsselung sicher nach außen bereitgestellt. Der gesamte Auslieferungsprozess ist durchgängig automatisiert:

* Continuous Integration (CI): GitHub Actions baut bei Code-Änderungen automatisch die Container-Images und pusht sie in die Amazon Elastic Container Registry (ECR).
* Continuous Deployment (GitOps): ArgoCD überwacht das Git-Repository auf Änderungen an den Kubernetes-Manifesten und synchronisiert den Zielzustand vollautomatisch in den EKS-Cluster.

## 3. Observability & Monitoring

Um maximale Transparenz über den Systemzustand und die Performance zu gewährleisten, wird Dynatrace (via Dynatrace Operator) als zentrale Observability-Plattform in den Cluster integriert. Dadurch werden sowohl die Infrastruktur-Metriken des Kubernetes-Clusters und des Reverse Proxys als auch das Laufzeitverhalten, verteilte Traces und Logs der Applikation lückenlos überwacht und analysiert.

## 4. Milestones
Geplant, können noch abweichen.

| # | Interne Deadline | Ergebnis |
|---|---|---|
| M1 | 03.01.2027 | App-MVP lokal containerisiert (Docker Compose); Terraform für VPC/EKS/ECR lauffähig (apply/destroy) |
| M2 | 10.01.2027 | CI-Pipeline nach ECR; ArgoCD deployt die App automatisch in EKS; Ingress und TLS funktionsfähig |
| M3 | 17.01.2027 | Dynatrace integriert (Metriken, Traces, Logs); End-to-End-Test von Commit bis Monitoring |
| M4 | 21.01.2027 | Feature und Code Freeze, Dokumentation, Probedurchlauf der Demo |
| – | 24.01.2027 | Abgabe und Präsentation |

## 5. Aufteilung der Arbeit

Die Web-Applikation inkl. Datenbank wird gemeinsam entwickelt (aufgeteilt in Frontend sowie Backend und DB-Schema). Der restliche Teil wird in zwei Arbeitspakete aufgeteilt, die parallel umgesetzt werden:

* **Arbeitspaket A (David Maier) – Infrastruktur & CI:** Terraform (VPC, EKS, ECR, IAM), GitHub-Actions-Pipeline, Ingress Controller und TLS
* **Arbeitspaket B (Andreas Neubauer) – Deployment & Observability:** Dockerfiles, Kubernetes-Manifeste, ArgoCD (Bootstrap und Applikationen), Dynatrace-Integration
* **Gemeinsam:** Web-Applikation, Architekturentscheidungen, Dokumentation und Präsentation

Wobei die Aufteilung je nach Schwierigkeit auch ein wenig schwanken kann.

---

## Applikation

Die Demo Applikation ist ein minimalistisches Forum. Die Logik ist bewusst klein gehalten, der Fokus liegt auf dem Deployment.

```
backend/    FastAPI + SQLAlchemy (Python)
frontend/   React + TypeScript (Vite), ausgeliefert via nginx (locally)
docker-compose.yml   lokaler Stack inkl. PostgreSQL
```

### Features

Login (legt den Benutzer beim ersten Login an), Beitrag erstellen, Beitrag ansehen, Kommentar hinzufügen, Like (Toggle).

### Lokale Entwicklung

```bash
docker compose up --build
# Frontend: http://localhost:9090  (nginx proxyt /api an das Backend)
```

### API

| Methode | Pfad | Auth | Zweck |
|---|---|---|---|
| GET | `/healthz` | – | Liveness/Readiness-Probe für Kubernetes |
| POST | `/api/login` | – | Login, liefert Token |
| GET | `/api/posts` | – | Beitragsliste |
| POST | `/api/posts` | ja | Beitrag erstellen |
| GET | `/api/posts/{id}` | – | Beitrag inkl. Kommentare |
| POST | `/api/posts/{id}/comments` | ja | Kommentar hinzufügen |
| POST | `/api/posts/{id}/like` | ja | Like setzen/entfernen |

Die Authentifizierung erfolgt über eine Signatur, die im `Authorization: Bearer`-Header mitgeschickt wird. Das Backend prüft die Signatur. Allerdings hat die Signatur kein Session-State und somit kein Ablaufdatum. Dies vereinfacht später wenn wir mehrere Backend-Replicas im Cluster haben, da wir dann kein Stateful Session-Management benötigen. Allerdings ist das Sicherheitstechnisch nicht optimal. Jedoch ist der Sicherheitsaspekt nicht der Fokus des Projektes.

### Konfiguration (Umgebungsvariablen Backend)

| Variable | Default | Bedeutung |
|---|---|---|
| `DATABASE_URL` | `sqlite:///./forum.db` | SQLAlchemy-URL |
| `SECRET_KEY` | `dev-secret` | Signatur von Token und Passwort-Hashes; im Cluster aus einem Secret |

# AWS Local Development
Configure AWS locally. First create a IAM user with access to the resources.
```sh
aws configure # set aws access key, secret key and region 
```
