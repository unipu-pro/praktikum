# praktikum-llm

Command line client for a local [Ollama](https://ollama.com) model, built during the course
Praktikum: Razvojne operacije.

```bash
pip install -r requirements.txt
python llm.py --version
OLLAMA_BASE_URL=http://localhost:11434 python llm.py status
python llm.py ask "What is CI?"
```

CI/CD with GitHub Actions (`.github/workflows/`), images in GitHub Container Registry
`ghcr.io/unipu-pro/praktikum-llm-<login>`:

| Workflow | Trigger | Image tags |
|---|---|---|
| `ci.yml` | pull request opened or updated | `:<branch>` |
| `deploy.yml` | push to `dev`, or called by `release.yml` | `:dev` |
| `release.yml` | tag `v*.*.*`, or called by `release_please.yml` | `:vX.Y.Z`, `:latest`, `:<commit-sha>` |

```bash
docker run --rm ghcr.io/unipu-pro/praktikum-llm-<login>:latest --version
```
