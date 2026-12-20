"""Read-only repository marker detection; never imports application code."""
from pathlib import Path


def detect_application(root):
    root = Path(root).resolve()
    if not root.is_dir():
        raise ValueError('Project directory does not exist.')
    markers = {'python': ['requirements.txt', 'pyproject.toml', 'app/main.py'], 'javascript': ['package.json'], 'java': ['pom.xml', 'build.gradle'], 'docker': ['Dockerfile'], 'jenkins': ['Jenkinsfile'], 'kubernetes': ['kubernetes', 'k8s'], 'terraform': ['infrastructure/terraform'], 'ansible': ['infrastructure/ansible'], 'monitoring': ['monitoring']}
    evidence = {k: [p for p in paths if (root / p).exists()] for k, paths in markers.items()}
    evidence = {k: v for k, v in evidence.items() if v}
    frameworks = []
    requirements = root / 'requirements.txt'
    if requirements.is_file():
        with requirements.open(encoding='utf-8', errors='replace') as f:
            text = f.read(65536)
        import re
        for name in ('flask', 'django', 'fastapi'):
            if re.search(r'^\s*' + name + r'(?=\s|[<>=!~;\[]|$)', text, re.I | re.M):
                frameworks.append(name)
    return {'technologies': sorted(evidence), 'frameworks': frameworks, 'marker_evidence': evidence, 'recommendations': ['Review existing deployment configuration before generating changes.'] if evidence else ['Inspect project structure manually.']}
