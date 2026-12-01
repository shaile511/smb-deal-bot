from datetime import date

import pytest
from test_followups import FakeSession

from quote_desk import cli, followups, store

SENT = date(2026, 11, 2)


@pytest.fixture
def db(tmp_path, monkeypatch):
    monkeypatch.setenv("DATABASE_URL", f"sqlite:///{tmp_path / 'qd.db'}")
    monkeypatch.delenv("LINEAR_API_KEY", raising=False)
    engine = store.get_engine()
    store.save_quote(engine, {"company": "Harbour Bakery", "contact_name": "Sam"}, {"lines": []}, 512.4, sent_on=SENT)
    return engine


def test_run_followups_without_linear_marks_them_due_locally(db, capsys):
    cli.main(["run-followups", "--today", "2026-11-07"])
    out = capsys.readouterr().out
    assert "LINEAR_API_KEY not set" in out
    assert "[due] - Follow up #1 with Sam at Harbour Bakery (Q-0001)" in out
    assert out.strip().endswith("2 follow-up(s) due.")
    assert [f["status"] for f in store.list_followups(db)] == ["due", "due", "scheduled"]


def test_run_followups_with_linear_prints_issue_ids(db, capsys, monkeypatch):
    monkeypatch.setattr(followups, "client_from_env", lambda: followups.LinearClient("key", "THE", FakeSession()))
    cli.main(["run-followups", "--today", "2026-11-04"])
    out = capsys.readouterr().out
    assert "[due] THE-1 Follow up #1" in out
    assert "1 follow-up(s) due." in out


def test_a_linear_failure_exits_non_zero(db, monkeypatch):
    def broken():
        raise followups.LinearError("team THE not found")

    monkeypatch.setattr(followups, "run_due", lambda *a, **k: broken())
    monkeypatch.setattr(followups, "client_from_env", lambda: None)
    with pytest.raises(SystemExit) as exc:
        cli.main(["run-followups"])
    assert exc.value.code == "[linear error] team THE not found"


def test_a_command_is_required():
    with pytest.raises(SystemExit) as exc:
        cli.main([])
    assert exc.value.code == 2
