# Exercices — Section 08 : Exploitation au quotidien

> Compagnon détaillé de `slides/08-exploitation.md`.
> Légende : 🟢 Read-only · 🟡 Bac-à-sable (`workshop-<prenom>`) · 🔴 Plateforme (à ne pas toucher).
>
> ⚠️ Les manips de maintenance (`drain`, `cordon`, unseal, nettoyage iSCSI) sont **démontrées par
> l'animateur** ou **décrites**, pas exécutées par les participants sur les vrais nœuds.

---

## Exercice 1 — Diagnostiquer comme le matin  🟢

**Objectif** : refaire le « tour du matin » et qualifier ce qu'on voit.

1. Liste tous les pods **non** `Running`/`Completed` du cluster. Pour chacun, dis s'il relève du
   niveau **Pod/Workload** ou **Node**.
2. Prends un pod en échec (ou un pod de `workshop-*` que tu casses volontairement) : `describe` +
   `logs --previous` → formule la cause probable en **une phrase**.
3. Vérifie : nœuds `Ready`, pression CPU/mémoire/disque, échéance des certs (`check-expiration`,
   lecture).

**Question de compréhension** : sur un `CrashLoopBackOff`, pourquoi `logs --previous` est-il
souvent plus utile que `logs` tout court ?

---

## Exercice 2 — Rédiger un mini-runbook  🟢

**Objectif** : transformer les incidents vécus en fiches réutilisables.

Choisis **2 incidents** parmi les 5 (crash VM, perte master, volume Longhorn/iSCSI, OpenBao
re-sealed, Calico cross-subnet). Pour chacun, rédige une fiche :

1. **Symptôme** observable.
2. **Niveau** de diagnostic (Pod / Workload / Node / Cluster).
3. **3 commandes** exactes de localisation (les premières à taper).
4. **Le piège** classique à éviter.

> Modèle de fiche fourni : `manifests/runbook-template.md`.

**Question de compréhension** : parmi tes 2 incidents, lequel a un état **hors de Kubernetes**
(que `kubectl` seul ne montre pas) et où vit cet état ?

---

## Exercice 3 (BONUS) — Provoquer et lire un CrashLoop  🟡

**Objectif** : créer une panne propre dans ton bac-à-sable et la diagnostiquer.

> Dans `workshop-<ton-prenom>`. Manifest `manifests/crashloop-demo.yaml`.

1. Déploie un pod qui **plante au démarrage** (commande qui `exit 1`) → observe le `CrashLoopBackOff`.
2. Lis `describe` (RestartCount, exit code) puis `logs --previous`.
3. Corrige la commande, ré-applique, vérifie le retour à `Running`.

**Question de compréhension** : que t'apprend le **`RestartCount`** et le **délai croissant** du
`BackOff` sur l'historique du pod ?
