# Fiche runbook — modèle

> Une fiche par incident. Garder court : c'est fait pour être lu **pendant** la panne.

## Incident : <nom court>

- **Symptôme** (ce qu'on observe) :
  <ce que voit l'utilisateur / la sortie kubectl>

- **Niveau de diagnostic** : ☐ Pod ☐ Workload ☐ Node ☐ Cluster ☐ Plateforme

- **Premières commandes** (localisation) :
  ```bash
  # 1.
  # 2.
  # 3.
  ```

- **État hors de Kubernetes ?** (où vit-il, le cas échéant) :
  <ex. session iSCSI sur l'OS / seal OpenBao / certs /etc/kubernetes/pki>

- **Le piège à éviter** :
  <ex. recréer le Secret au lieu d'unseal la source>

- **Renvoi** : DAT Cluster §[à compléter par Thibaud] / runbook interne
