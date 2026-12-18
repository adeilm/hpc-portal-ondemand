# Nœud de calcul : image de base + JupyterLab (lancé par Slurm depuis le portail).
FROM hpc-portal/base

RUN dnf -y install python3.12 python3.12-pip nmap-ncat openssl lsof \
 && dnf clean all \
 && python3.12 -m pip install --no-cache-dir jupyterlab numpy
