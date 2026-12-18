# Image de base commune : Rocky Linux 9 + Slurm + Munge + comptes utilisateurs.
# Utilisée par slurmctld, slurmdbd, les nœuds de calcul et (comme base) par Open OnDemand.
FROM rockylinux/rockylinux:9

RUN dnf -y install epel-release dnf-plugins-core \
 && dnf config-manager --set-enabled crb \
 && dnf -y install \
      slurm slurm-slurmctld slurm-slurmd slurm-slurmdbd \
      munge openssh-server openssh-clients \
      procps-ng iproute hostname sudo which python3 nano \
 && dnf clean all

# Mêmes comptes, mêmes UID sur toutes les machines (comme avec FreeIPA/LDAP en production).
RUN (getent passwd slurm || useradd -r -u 450 -U -M -d /var/lib/slurm -s /sbin/nologin slurm) \
 && groupadd -g 3000 research \
 && useradd -M -u 2001 -g research -d /home/alice -s /bin/bash alice \
 && useradd -M -u 2002 -g research -d /home/bob   -s /bin/bash bob

RUN mkdir -p /var/spool/slurmctld /var/spool/slurmd /var/log/slurm /run/slurm /run/munge \
 && chown slurm:slurm /var/spool/slurmctld /var/log/slurm /run/slurm \
 && chown munge:munge /run/munge

# Réseau interne du cluster : pas de question sur les clés d'hôte entre nos machines.
# ssh refuse un fichier de config modifiable par le groupe : forcer 644.
COPY --chmod=0644 ssh_cluster.conf /etc/ssh/ssh_config.d/99-cluster.conf
COPY entrypoint.sh /usr/local/sbin/entrypoint.sh
RUN chmod 755 /usr/local/sbin/entrypoint.sh

ENTRYPOINT ["/usr/local/sbin/entrypoint.sh"]
