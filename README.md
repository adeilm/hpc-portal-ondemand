# Portail Web HPC avec Open OnDemand

**Sujet 8 : conception d'un portail Web d'accès aux ressources HPC et de soumission des travaux avec Open OnDemand.**
Faculté des Sciences de Sfax. Encadrant : Pr. Mohamed Ben Aouicha.
Groupe 8 : Nour Abed, Mohamed Ali Abid, Med Salim Gharsellaoui, Yessine Abdelmaksoud.

Ce dépôt est la **partie réalisée** de notre architecture : une version réduite mais réelle, qui tourne sur un seul ordinateur avec Docker.
Un chercheur ouvre `https://localhost`, se connecte avec **mot de passe + code du téléphone**, lance un calcul ou **Jupyter sur un nœud du cluster**, et suit le cluster dans **Grafana**.

➡️ Ce qui est réalisé, simplifié ou seulement conçu : [docs/realise-vs-concu.md](docs/realise-vs-concu.md)
➡️ Déroulé de la démonstration : [docs/demo-script.md](docs/demo-script.md)

## Architecture réalisée

```mermaid
flowchart LR
  U["Navigateur<br/>(chercheur)"] -->|"HTTPS 443<br/>seul port ouvert"| OOD

  subgraph ACCES["Zone accès"]
    OOD["Open OnDemand 4.2.6<br/>Apache + un NGINX par utilisateur"]
  end

  subgraph GESTION["Zone gestion (réseau interne)"]
    KC["Keycloak<br/>mot de passe + code TOTP"]
    LDAP["OpenLDAP<br/>(rôle de FreeIPA)"]
    CTL["Slurm<br/>slurmctld + slurmdbd"]
    DB[("MariaDB<br/>historique")]
    MON["Prometheus + Grafana"]
  end

  subgraph CALCUL["Zone calcul (réseau interne)"]
    C1["Nœud c1<br/>slurmd + Jupyter"]
    C2["Nœud c2<br/>slurmd + Jupyter"]
  end

  HOME[("/home partagé<br/>(rôle de NFS)")]

  OOD -->|"connexion OIDC (/auth)"| KC
  KC -->|"vérifie le mot de passe"| LDAP
  OOD -->|"sbatch / squeue"| CTL
  CTL --> DB
  CTL -->|"lance les travaux"| C1 & C2
  OOD -->|"/node/c1/… (Jupyter)"| C1
  OOD -->|"/grafana"| MON
  MON -.->|"mesures"| CTL & C1 & C2
  OOD --- HOME
  C1 --- HOME
  C2 --- HOME
```

| Zone | Services | Joignable depuis l'extérieur ? |
|---|---|---|
| Accès | portail Open OnDemand (+ Keycloak derrière `/auth`) | oui, **uniquement le port 443** |
| Gestion | Keycloak, OpenLDAP, Slurm, MariaDB, Prometheus, Grafana | non (réseau Docker `internal`) |
| Calcul | nœuds c1 et c2 | non (réseau Docker `internal`) |

## Lancer le projet

**Prérequis :** Linux avec Docker 24+ et Docker Compose v2, environ 8 Go de RAM libres, port 443 libre.

```bash
git clone https://github.com/adeilm/hpc-portal-ondemand.git && cd hpc-portal-ondemand
./scripts/gen-env.sh        # crée .env avec des mots de passe aléatoires (une seule fois)
docker compose build init   # image de base (Rocky Linux 9 + Slurm), à construire en premier
docker compose build        # les autres images : 10 à 15 minutes la première fois
docker compose up -d        # démarre les services (11 restent en marche)
./scripts/smoke-test.sh     # environ 1 minute : doit finir par « 0 KO »
```

Puis ouvrir **https://localhost** (certificat auto-signé : accepter l'avertissement du navigateur).

- Utilisateur : `alice` (ou `bob`). Mot de passe : ligne `ALICE_PASSWORD` du fichier `.env`.
- À la première connexion, Keycloak affiche un **QR code** : le scanner avec Google Authenticator, Microsoft Authenticator ou FreeOTP, puis taper le code à 6 chiffres.

## Ce que l'on peut faire dans le portail

| Action | Où dans le portail | Ce qui se passe |
|---|---|---|
| Se connecter | `https://localhost` | Keycloak vérifie le mot de passe dans LDAP, puis le code du téléphone |
| Gérer ses fichiers | Files → Répertoire Personnel | `/home/alice`, partagé avec les nœuds |
| Écrire et lancer un calcul | Jobs → Job Composer | le script part dans Slurm (`sbatch`) et tourne sur c1 ou c2 |
| Suivre ses calculs | Jobs → Active Jobs | état en direct (`squeue`) |
| Ouvrir Jupyter | Interactive Apps → Jupyter → Lancer | Slurm réserve un cœur sur un nœud, JupyterLab s'ouvre dans le navigateur |
| Terminal | Clusters → Cluster HPC Accès Shell | terminal dans le navigateur |
| Surveiller le cluster | Surveillance | tableau de bord Grafana « Cluster HPC - Groupe 8 », même connexion |

## Sécurité (lien avec le rapport, OWASP Top 10)

| Risque | Mesure réalisée |
|---|---|
| A01 Contrôle d'accès | chaque utilisateur a son propre serveur web (NGINX) qui tourne avec **son** compte Linux ; `/home/*` en `700` : bob ne lit pas les fichiers d'alice |
| A02 Configuration | un seul port ouvert (443) ; Keycloak, Grafana, Slurm et MariaDB sur des réseaux internes |
| A03 Chaîne logicielle | Open OnDemand 4.2.6 (version à jour) ; images officielles avec version fixée (Keycloak 26.4, Grafana 12.1, Prometheus 3.5, MariaDB 11.4) |
| A04 Chiffrement | HTTPS uniquement (TLS 1.2 / 1.3) |
| A07 Authentification | Keycloak : mot de passe (LDAP) **+ code TOTP obligatoire**, blocage après 5 échecs ; le portail ne voit jamais le mot de passe |
| A07 (Grafana) | Grafana ne fait confiance qu'à l'adresse du portail ; un faux en-tête envoyé de l'extérieur est renvoyé vers Keycloak |
| A09 Journalisation | journaux Apache, Keycloak (événements de connexion) et historique Slurm dans MariaDB |
| Secrets | tous les mots de passe dans `.env`, jamais dans Git (`.gitignore`) |

## Commandes utiles

```bash
docker compose ps                         # état des services
docker compose logs -f ondemand           # journal du portail
docker compose exec slurmctld sinfo       # état des nœuds
docker compose exec slurmctld squeue      # travaux en cours
./scripts/reset-otp.sh alice              # téléphone perdu : redemander le QR code
docker compose stop                       # arrêter (les données sont gardées)
docker compose down -v                    # tout effacer, données comprises
```

## Contenu du dépôt

| Dossier | Contenu |
|---|---|
| `docker-compose.yml` | les 13 services (dont 2 d'initialisation) et les 3 zones réseau |
| `images/` | images Rocky Linux 9 : base Slurm, nœud de calcul (+ JupyterLab), portail OnDemand |
| `slurm/` | configuration Slurm (cluster `hpc`, partition `cpu`, nœuds c1 et c2) |
| `ondemand/` | configuration du portail, cluster, menus, application Jupyter |
| `keycloak/` | royaume `hpc` : client OIDC, code TOTP obligatoire, lien avec LDAP |
| `ldap/` | comptes alice et bob (sans mot de passe dans Git) |
| `monitoring/` | Prometheus, Grafana, nos deux petits exportateurs (Slurm, nœuds) |
| `scripts/` | création de `.env`, tests automatiques, remise à zéro du code TOTP |
| `docs/` | réalisé / conçu, scénario de démonstration |

## Limites (version de démonstration)

Certificat auto-signé, Keycloak en mode `start-dev`, pas de GPU, pas de BeeGFS ni d'Apptainer, déploiement par Docker Compose au lieu d'Ansible.
Détails et raisons : [docs/realise-vs-concu.md](docs/realise-vs-concu.md).
