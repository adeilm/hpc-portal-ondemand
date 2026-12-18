# Portail Open OnDemand 4.2 sur Rocky Linux 9.
# Part de l'image de base : mêmes comptes, même Slurm, même Munge que le cluster.
FROM hpc-portal/base

RUN dnf -y module enable ruby:3.3 nodejs:22 \
 && dnf -y install https://yum.osc.edu/ondemand/4.2/ondemand-release-web-4.2-1.el9.noarch.rpm \
 && dnf -y install ondemand mod_ssl httpd-tools openssl \
 && dnf clean all

# Connexion par Keycloak (OpenID Connect)
RUN dnf -y install mod_auth_openidc && dnf clean all

# Pas de bureau à distance dans la démo : on retire cette application
RUN rm -rf /var/www/ood/apps/sys/bc_desktop

# Interface en français (tableau de bord et Job Composer)
RUN for app in dashboard myjobs; do mkdir -p /etc/ood/config/apps/$app \
      && echo "OOD_LOCALE=fr-CA" > /etc/ood/config/apps/$app/env; done

COPY ssl.conf /etc/httpd/conf.d/ssl.conf
COPY ood-entrypoint.sh /usr/local/sbin/ood-entrypoint.sh
RUN chmod 755 /usr/local/sbin/ood-entrypoint.sh

EXPOSE 443
ENTRYPOINT ["/usr/local/sbin/ood-entrypoint.sh"]
