# Installation Infisical

Oui. Pour **ton Ubuntu 26**, je te conseille de commencer par **Infisical self-hosted avec Docker Compose**. C'est le chemin le plus simple pour avoir un vrai coffre local avec UI + API + CLI, et la documentation officielle utilise précisément cette architecture pour un nœud local. ([Infisical Blog][1])

> **Important :** je te conseille de faire d'abord une installation locale fonctionnelle, puis de sécuriser/adapter l'accès. Ne commence pas par exposer Infisical sur Internet.

## 1. Architecture que je te propose

Sur ton Ubuntu :

```text
~/infisical/
├── docker-compose.yml
└── .env
```

Docker lancera :

```text
┌───────────────────────────────┐
│          Ubuntu 26            │
│                               │
│  ┌─────────────────────────┐  │
│  │       Infisical         │  │
│  │       Web + API         │  │
│  └──────────┬──────────────┘  │
│             │                 │
│       ┌─────┴─────┐           │
│       ▼           ▼           │
│   PostgreSQL     Redis        │
│                               │
└───────────────────────────────┘
```

Infisical est stateless ; PostgreSQL contient les données persistantes, notamment les secrets chiffrés, tandis que Redis sert notamment au cache et aux tâches en arrière-plan. ([Infisical Blog][1])

---

# 2. Vérifier Docker

```bash
docker --version
docker compose version
```

Si tu n'as pas Docker :

```bash
sudo apt update
sudo apt install -y docker.io docker-compose-plugin
```

Puis :

```bash
sudo systemctl enable --now docker
```

Vérifie :

```bash
docker run --rm hello-world
```

---

# 3. Créer le répertoire Infisical

```bash
mkdir -p ~/infisical
cd ~/infisical
```

Les fichiers officiels de configuration Docker Compose peuvent être récupérés directement depuis Infisical. ([Infisical Blog][1])

Je te conseille toutefois de **ne pas copier aveuglément un `docker-compose.yml` trouvé dans un blog ou un dépôt tiers** : utilise la version correspondant à la documentation officielle actuelle.

Tu peux commencer par récupérer les fichiers depuis la documentation officielle :

[Installation self-hosted Infisical avec Docker Compose](https://infisical.com/docs/self-hosting/deployment-options/docker-compose?utm_source=chatgpt.com)

---

# 4. Générer les secrets internes d'Infisical

C'est **très important**.

Infisical lui-même possède des clés/secrets internes.

Par exemple :

```bash
openssl rand -hex 16
```

Tu vas notamment avoir besoin de générer les valeurs cryptographiques demandées par le `.env`.

**Ne les génère pas à chaque redémarrage.**

Et surtout :

> **Sauvegarde impérativement la clé de chiffrement d'Infisical.**

Si tu perds cette clé alors que PostgreSQL contient tes secrets chiffrés, tu peux perdre l'accès aux secrets. La documentation officielle insiste également sur ce point. ([Infisical Blog][1])

Je créerais donc :

```text
~/infisical/.env
```

avec des permissions restrictives :

```bash
chmod 600 .env
```

---

# 5. Pour ton premier déploiement : localhost uniquement

Je mettrais :

```text
http://localhost
```

ou :

```text
http://localhost:80
```

comme URL initiale.

**Pas de Tailscale Funnel, pas de Cloudflare Tunnel, pas de port forwarding Internet.**

Tu peux accéder à Infisical depuis ton navigateur Ubuntu :

```text
http://localhost
```

Cela correspond d'ailleurs au scénario de démonstration officiel pour une instance locale. ([Infisical Blog][1])

---

# 6. Démarrer Infisical

Une fois `docker-compose.yml` et `.env` configurés :

```bash
docker compose up -d
```

Puis :

```bash
docker compose ps
```

Tu devrais avoir les trois briques principales :

```text
infisical
postgres
redis
```

Puis :

```bash
docker compose logs -f
```

---

# 7. Tester le serveur

L'instance doit exposer son endpoint de santé.

Tu peux tester :

```bash
curl http://localhost/api/status
```

L'installation officielle utilise également un health endpoint pour vérifier que le serveur communique correctement avec PostgreSQL et Redis. ([Infisical Blog][1])

---

# 8. Créer ton compte administrateur

Ouvre :

```text
http://localhost
```

et crée ton compte.

Ensuite crée ton premier projet, par exemple :

```text
Personal
```

avec les environnements :

```text
dev
```

ou les environnements standards que tu souhaites utiliser.

Par exemple :

```text
Personal
└── dev
    ├── ANTHROPIC_API_KEY
    ├── OPENAI_API_KEY
    ├── GITHUB_TOKEN
    └── DB_PASSWORD
```

---

# 9. Installer maintenant le CLI

C'est **le composant qui m'intéresse le plus pour ton usage**.

La méthode Debian/Ubuntu officielle actuelle est :

```bash
curl -1sLf \
  'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.deb.sh' \
  | sudo -E bash

sudo apt-get update
sudo apt-get install -y infisical
```

Cette méthode est documentée par Infisical pour les environnements Ubuntu/Debian. ([Infisical Blog][2])

Puis :

```bash
infisical --version
```

---

# 10. Connecter le CLI à TON Infisical

Puisque ton serveur n'est pas Infisical Cloud mais :

```text
http://localhost
```

connecte le CLI à ton instance :

```bash
infisical login --domain=http://localhost
```

Le CLI va te rediriger vers ton instance locale pour l'authentification. C'est également le workflow présenté dans la procédure officielle self-hosted. ([Infisical Blog][1])

---

# 11. Ton premier secret

Dans l'interface Infisical, crée par exemple :

```text
ANTHROPIC_API_KEY
```

Puis dans le terminal :

```bash
infisical secrets
```

Tu dois pouvoir consulter les secrets auxquels ton identité a accès.

---

# 12. Le test vraiment intéressant

Crée une petite application :

```bash
mkdir ~/test-infisical
cd ~/test-infisical
```

Puis :

```bash
infisical init
```

Le CLI va associer ce répertoire à ton projet Infisical. ([Infisical Blog][1])

Ensuite :

```bash
infisical run --env=dev -- env
```

Tu devrais voir les variables injectées.

Par exemple :

```text
ANTHROPIC_API_KEY=...
GITHUB_TOKEN=...
```

Mais **elles ne sont pas stockées dans ton projet Git**.

Le principe est :

```text
                 Infisical
                     │
                     │ secrets
                     ▼
             infisical run
                     │
                     │ variables temporaires
                     ▼
                 process
```

Infisical documente précisément ce mécanisme `infisical run` pour injecter les secrets au runtime. ([Infisical Blog][1])

---

# 13. Et ton objectif initial devient immédiatement possible

Tu peux maintenant avoir dans ton projet :

```text
config.yaml
```

avec :

```yaml
database:
  host: postgres.local
  port: 5432
  username: myapp
  password: ${DB_PASSWORD}
```

et :

```bash
infisical run --env=dev -- ./myapp
```

Le secret réel vient du coffre.

Donc :

```text
Git
 │
 └── config.yaml
       │
       └── ${DB_PASSWORD}
                  │
                  ▼
             Infisical
                  │
                  ▼
              Application
```

**Aucun SOPS nécessaire.**

---

# 14. Je ferais ensuite une étape supplémentaire pour ton cas

Une fois cette installation fonctionnelle, je ne commencerais **pas** immédiatement par MCP.

Je validerais successivement :

```text
① Infisical fonctionne
        ↓
② CLI fonctionne
        ↓
③ secrets injectés avec infisical run
        ↓
④ Machine Identity
        ↓
⑤ Agent Proxy
        ↓
⑥ Claude Code
        ↓
⑦ Hermes
```

Cela permet d'isoler les problèmes.

Et surtout, pour ton usage agentique, l'étape **Machine Identity + Agent Proxy** est beaucoup plus intéressante que de simplement faire :

```bash
export ANTHROPIC_API_KEY=...
```

Infisical positionne justement son infrastructure actuelle autour du principe que l'agent peut utiliser des placeholders tandis que le vrai secret est ajouté au niveau du proxy et ne revient pas dans le contexte de l'agent. ([Infisical Blog][3])

---

## ⚠️ Un point que je modifierais par rapport à nos échanges précédents

La tarification officielle actuelle indique que le **Free self-hosted** fournit notamment :

* Dashboard UI
* API
* CLI
* SDK
* Kubernetes Operator
* Infisical Agent
* self-hosting
* intégrations
* secret referencing/overrides

mais **Secret Rotation est dans Pro et Dynamic Secrets dans Enterprise**. ([Infisical Blog][4])

Donc pour notre installation initiale, je viserais explicitement :

> **Infisical Free self-hosted + CLI + secrets statiques + Agent/Proxy**

et **pas** dynamic PostgreSQL.

---

### Mon conseil pour ton installation

Ne lance pas encore une grosse configuration. Fais simplement :

```text
Ubuntu 26
   │
   ├── Docker
   │
   └── Infisical
         │
         ├── PostgreSQL
         ├── Redis
         │
         └── CLI
               │
               └── infisical run
```

Puis on pourra faire **l'étape suivante ensemble : installer Infisical proprement avec un `docker-compose.yml` adapté à ton Ubuntu 26**, notamment avec **volumes persistants, sauvegarde PostgreSQL, secrets internes, localhost/Tailscale et aucun service exposé sur Internet**.

[1]: https://infisical.com/videos/self-host-infisical?utm_source=chatgpt.com "Self Host Infisical with Docker Compose"
[2]: https://infisical.com/blog/azure-devops-secrets-management-with-infisical?utm_source=chatgpt.com "Azure DevOps Secrets Management with Infisical"
[3]: https://infisical.com/?utm_source=chatgpt.com "Infisical | The modern security platform for developers and agents"
[4]: https://infisical.com/pricing?utm_source=chatgpt.com "Pricing"

