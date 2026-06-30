# Exercices — Section 03 : Réseau, exposition & stockage

> Compagnon détaillé de `slides/03-reseau-stockage.md`.
> Légende : 🟢 Read-only · 🟡 Bac-à-sable (`workshop-<prenom>`) · 🔴 Plateforme (à ne pas toucher).

---

## Exercice 1 — Descendre la chaîne d'exposition  🟢

**Objectif** : suivre une requête de l'ingress jusqu'au pod et savoir où elle casserait.

Pour `homologation.dev-ia.headmind.com` :

1. Retrouve l'`Ingress` (quel namespace, quel hôte, quel Service cible, quel port).
2. Récupère les **endpoints** du Service cible : combien de pods répondent réellement ?
3. Remonte aux pods : sont-ils `Ready` ? Le sélecteur du Service matche-t-il bien leurs labels ?
4. Trouve l'IP externe de `ingress-nginx` et le **pool MetalLB** d'où elle provient.

**Question de compréhension** : associe chaque erreur à la **première couche** à inspecter —
`502 Bad Gateway`, `404 Not Found`, *connexion refusée / timeout*.

---

## Exercice 2 — Auditer un volume Longhorn  🟢

**Objectif** : distinguer « nombre de replicas » et « répartition réelle ».

1. Choisis un PVC de `homol-dev`. Remonte au `Volume` Longhorn correspondant.
2. Liste ses `replicas.longhorn.io` et note **sur quels nœuds** ils sont posés.
3. Compte le nombre de **nœuds distincts** : la redondance annoncée est-elle réelle ?
4. Décris le scénario de panne : si le nœud portant le plus de replicas tombe, que devient le PVC ?

**Question de compréhension** : pourquoi « 3 replicas » n'implique-t-il pas « tolère la perte
d'un nœud » ? Quel champ Longhorn faut-il regarder en plus du nombre ?

---

## Exercice 3 (BONUS) — Exposer un service dans ton bac-à-sable  🟡

**Objectif** : créer la chaîne Service → (Ingress) toi-même, en petit.

> Dans `workshop-<ton-prenom>`. Manifests dans `manifests/`.

1. Déploie un petit backend HTTP (image interne `registry.headmind.com/...` —
   `[à compléter par Thibaud]`) avec un `Service` ClusterIP.
2. Vérifie les **endpoints** du Service, puis teste l'accès **depuis un autre pod** du cluster
   (`<svc>.workshop-<prenom>.svc.cluster.local`).
3. (Si autorisé) crée un `Ingress` `<prenom>.dev-ia.headmind.com` et teste la résolution.

**Question de compréhension** : pourquoi un `Service` ClusterIP fraîchement créé peut-il avoir
**zéro endpoint** alors que le pod tourne ? (indice : labels / `readinessProbe`)
