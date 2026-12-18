# Scénario de la vidéo de démonstration (4 à 5 minutes)

## Avant d'enregistrer (10 minutes)

1. Démarrer : `docker compose up -d`, attendre 1 minute, puis `./scripts/smoke-test.sh` → doit afficher **0 KO**.
2. Remettre le code d'alice à zéro, pour montrer le QR code : `./scripts/reset-otp.sh alice`.
   Sur le téléphone, supprimer l'ancienne entrée « alice » dans l'application d'authentification.
3. Navigateur : ouvrir une fois `https://localhost`, accepter l'avertissement du certificat, puis **fermer l'onglet** (pour repartir de la page de connexion).
4. Ouvrir un terminal dans le dossier du projet, police assez grande.
5. Avoir le mot de passe d'alice sous la main (ligne `ALICE_PASSWORD` du fichier `.env`) **sans l'afficher à l'écran**.
6. Enregistreur d'écran (GNOME : Ctrl+Maj+Alt+R) ; couper les notifications.

## Déroulé

| # | Temps | À l'écran | À dire (exemple) |
|---|---|---|---|
| 1 | 0:00 | README sur GitHub : schéma « Architecture réalisée » | « Voici la partie réalisée de notre architecture : le portail Open OnDemand, Slurm, Keycloak, Jupyter et la supervision, sur un seul ordinateur avec Docker. » |
| 2 | 0:30 | Terminal : `docker compose ps` | « Douze services, répartis en trois zones réseau : accès, gestion et calcul. Seul le port 443 est ouvert vers l'extérieur. » |
| 3 | 0:50 | Navigateur : `https://localhost` → page Keycloak « Se connecter à Portail HPC » | « Le portail renvoie vers Keycloak. Le mot de passe est vérifié dans l'annuaire LDAP ; le portail ne le voit jamais. » |
| 4 | 1:10 | alice + mot de passe → **QR code** → scan avec le téléphone → code à 6 chiffres | « À la première connexion, on enregistre le téléphone. Ensuite, il faut toujours le mot de passe **et** le code : c'est la double authentification. » |
| 5 | 1:40 | Tableau de bord « Portail HPC - Groupe 8 », « Connecté en tant que alice » | « Alice a maintenant son propre serveur web, qui tourne avec son compte Linux. » |
| 6 | 1:55 | Jobs → Job Composer → New Job → From Default Template → ouvrir le script, mettre `hostname` puis `sleep 60` → Submit | « Alice écrit un petit calcul et le soumet. Le portail l'envoie à Slurm, l'ordonnanceur du cluster. » |
| 7 | 2:25 | Jobs → Active Jobs : le travail est *Running* sur c1 ou c2 ; à la fin, le fichier `slurm-<numéro>.out` apparaît dans le dossier du travail | « Slurm l'a placé sur un nœud de calcul, et le résultat revient dans le dossier d'alice. » |
| 8 | 2:40 | Interactive Apps → Jupyter → Durée 1 h, 1 cœur → **Lancer** → carte *Running* sur c1/c2 → **Se connecter à Jupyter** | « Pour Jupyter, même chose : Slurm réserve un cœur sur un nœud et le notebook s'ouvre dans le navigateur. » |
| 9 | 3:10 | Dans JupyterLab : nouveau notebook, taper `import socket; socket.gethostname()` → affiche `c1` ou `c2` | « La preuve : le code tourne sur le nœud de calcul, pas sur le portail. » |
| 10 | 3:30 | Menu **Surveillance** → Grafana « Cluster HPC - Groupe 8 » | « La supervision avec Prometheus et Grafana : travaux en cours, cœurs alloués, CPU et mémoire de chaque nœud. Même connexion, pas de deuxième mot de passe. » |
| 11 | 3:55 | Clusters → Cluster HPC Accès Shell → `ls /home/bob` → *Permission denied* | « Isolation : alice ne peut pas lire les fichiers de bob. » |
| 12 | 4:10 | Terminal : `./scripts/smoke-test.sh` → « 23 OK, 0 KO » (on peut accélérer ce passage) | « Un script vérifie tout automatiquement : Slurm, connexion, Jupyter, supervision et sécurité. » |
| 13 | 4:30 | Diapositive / tableau « Réalisé / Conçu » | « Les parties qui demandent du vrai matériel, GPU, BeeGFS et Apptainer, restent au stade de la conception. Le dépôt GitHub contient tout le code. » |

## Si quelque chose bloque pendant l'enregistrement

| Problème | Solution |
|---|---|
| Le code du téléphone est refusé | vérifier l'heure du téléphone (réglage automatique) ; attendre le code suivant |
| Page 503 après la connexion | `docker compose restart ondemand`, puis recharger |
| Jupyter reste en *Queued* | `docker compose exec slurmctld sinfo` : les nœuds doivent être `idle` ; sinon `docker compose restart slurmctld c1 c2` |
| Grafana vide au début | attendre 30 secondes (une mesure toutes les 10 secondes) |
