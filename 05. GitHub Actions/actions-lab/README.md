# praktikum-llm

Command line client for a local [Ollama](https://ollama.com) model, built during the course
Praktikum: Razvojne operacije.

```bash
pip install -r requirements.txt
python llm.py --version
OLLAMA_BASE_URL=http://localhost:11434 python llm.py status
python llm.py ask "What is CI?"
```

Every pull request builds, tests and pushes the Docker image to GitHub Container Registry
(`.github/workflows/ci.yml`), tagged with the SHA of the commit it was built from:
```bash
docker run --rm ghcr.io/unipu-pro/praktikum-llm-<login>:<commit-sha> --version
```
