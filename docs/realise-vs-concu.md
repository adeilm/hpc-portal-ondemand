# Réalisé / Simplifié / Conçu

Réponse à la demande du professeur : « préciser explicitement les parties réalisées dans votre architecture ».

> **En une phrase :** nous avons réalisé le cœur de l'architecture (portail, Slurm, connexion avec code, Jupyter, supervision) dans Docker, sur un seul ordinateur portable. Les parties qui demandent du vrai matériel (GPU, BeeGFS, Apptainer) restent au stade de la conception.

## 1. Tableau par composant

| Composant du rapport | Statut | Dans ce dépôt | Comment le vérifier |
|---|---|---|---|
| Open OnDemand 4.2.6 (Apache + un serveur NGINX par utilisateur) | ✅ Réalisé | `images/ondemand/`, `ondemand/` | `https://localhost` |
| Slurm (ordonnanceur) + MariaDB (historique) | ✅ Réalisé | `slurm/`, services `slurmctld`, `slurmdbd`, `mariadb` | `sinfo`, `sacct` |
| 2 nœuds de calcul (CPU) | ✅ Réalisé | services `c1`, `c2` | menu *Clusters* ou `sinfo` |
| Keycloak + code du téléphone (2FA, TOTP) | ✅ Réalisé | `keycloak/hpc-realm.json` | première connexion : QR code |
| Jupyter lancé sur un nœud de calcul | ✅ Réalisé | `ondemand/apps/bc_jupyter/` | *Interactive Apps → Jupyter* |
| Prometheus + Grafana (supervision) | ✅ Réalisé | `monitoring/` | menu *Surveillance* |
| Isolation entre utilisateurs | ✅ Réalisé | droits `700` sur `/home/*`, un NGINX par personne | bob ne peut pas lire `/home/alice` |
| Un seul port ouvert (443, HTTPS) | ✅ Réalisé | `docker-compose.yml` | Keycloak, Grafana, Slurm non joignables directement |
| FreeIPA (annuaire) | 🟡 Simplifié → OpenLDAP | `ldap/` | comptes alice et bob |
| NFS (`/home` partagé) | 🟡 Simplifié → volume Docker partagé | volume `home` | même fichier visible du portail et des nœuds |
| 4 zones réseau + pare-feu | 🟡 Simplifié → 3 réseaux Docker (accès, gestion, calcul) | `docker-compose.yml` | `gestion` et `calcul` sont `internal` |
| Rocky Linux | 🟡 Simplifié → images Rocky Linux 9 (conteneurs) | `images/` | |
| Nœuds GPU | ⚪ Conçu seulement | — | |
| BeeGFS (`/scratch` rapide) | ⚪ Conçu seulement | — | |
| Apptainer (conteneurs pour les calculs) | ⚪ Conçu seulement | — | |
| Déploiement Ansible + Git | ⚪ Conçu seulement (Docker Compose joue ce rôle) | — | |
| Portail de secours, durcissement NIST SP 800-223 | ⚪ Conçu seulement | — | |

## 2. Pourquoi ces parties ne sont pas réalisées

| Partie | Raison |
|---|---|
| Nœuds GPU | Pas de serveur GPU ; un portable ne peut pas simuler un vrai GPU. |
| BeeGFS | Système de fichiers réparti sur plusieurs disques et serveurs ; sur un seul portable il ne prouverait rien. |
| Apptainer | Nos nœuds sont déjà des conteneurs Docker ; un conteneur dans un conteneur demande des privilèges spéciaux. |
| FreeIPA réel | Demande systemd et Kerberos, très lourd dans Docker ; remplacé par OpenLDAP (la base de FreeIPA). |
| Ansible | Fait pour de vrais serveurs ou VM ; Docker Compose joue le même rôle (une commande installe tout). |
| 4 vraies zones | Demandent pare-feux et réseaux séparés ; montrées avec des réseaux Docker (même idée, plus petite). |
| Portail de secours, NIST | Pour la production : plusieurs serveurs et des semaines de travail. |

## 3. Pourquoi une version réduite

1. **Matériel :** il faudrait 6 à 10 serveurs, des GPU et des disques rapides ; nous avons un portable de 14 Go de RAM.
2. **Temps :** échéance le 19 décembre ; un vrai cluster prend des semaines.
3. **Le sujet demande une conception** ; le professeur indique que nous pouvons étendre ce travail.
4. **Une petite version réelle prouve que la conception fonctionne :** connexion avec code, calcul sur un nœud, Jupyter et isolation entre utilisateurs, c'est le cœur du projet.

## 4. Écarts techniques à connaître

| Point | Démo | Production |
|---|---|---|
| Certificat HTTPS | auto-signé (avertissement du navigateur) | certificat de l'établissement |
| Keycloak | mode `start-dev`, base interne | mode `start`, base PostgreSQL, HTTPS |
| Grafana | fait confiance au portail (en-tête `X-WEBAUTH-USER`, accepté seulement depuis l'adresse du portail) | idem ou OIDC direct |
| Supervision des nœuds | petit script maison (`monitoring/node-metrics.py`) qui lit le cgroup du nœud | `node_exporter` sur chaque serveur |
| Limites des travaux | Slurm ne coupe pas les processus par cgroup (`proctrack/linuxproc`) | `proctrack/cgroup` + `task/cgroup` |
