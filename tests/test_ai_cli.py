import json
import pytest
from ai_engine.application_detector import detect_application
from ai_engine.reporter import save_report
from ai_engine import cli


def test_detection(tmp_path):
    (tmp_path / 'requirements.txt').write_text('Flask==3.1.3\n')
    (tmp_path / 'Dockerfile').touch()
    result = detect_application(tmp_path)
    assert result['frameworks'] == ['flask']
    assert 'docker' in result['technologies']


def test_unknown(tmp_path):
    assert detect_application(tmp_path)['technologies'] == []


def test_report_no_overwrite(tmp_path):
    path = tmp_path / 'report.json'
    save_report({'mode': 'rule_based'}, path)
    assert json.loads(path.read_text())['mode'] == 'rule_based'
    with pytest.raises(FileExistsError):
        save_report({}, path)


def test_detect_only(tmp_path, monkeypatch, capsys):
    def forbidden(*args, **kwargs):
        raise AssertionError('Unexpected collection')
    monkeypatch.setattr(cli, 'analyze_live', forbidden)
    assert cli.main(['--detect-only', '--project-root', str(tmp_path)]) == 0
    assert 'application' in json.loads(capsys.readouterr().out)


def test_cli_modes(tmp_path, monkeypatch, capsys):
    monkeypatch.setattr(cli, 'analyze_live', lambda config, use_ai: {'mode': 'gemini' if use_ai else 'rule_based'})
    for flags, mode in [([], 'rule_based'), (['--ai'], 'gemini')]:
        assert cli.main(['--project-root', str(tmp_path), *flags]) == 0
        assert json.loads(capsys.readouterr().out)['mode'] == mode
